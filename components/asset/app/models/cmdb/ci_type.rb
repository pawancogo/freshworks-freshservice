require 'ancestry'
class Cmdb::CiType < ApplicationRecord
   xss_sanitize :only => [:name,:description,:label], :plain_sanitizer => [:name,:description,:label]
   include Cmdb::CmdbConstants
   include Cmdb::CmdbHelper
   include Itil::RestrictIfDefault
   include Itil::SaveModelChanges
   include Asset::RefIdHelper
   include Asset::Cache::CiType
   include FsRabbitMq::Publisher
   include ::UtilityConcerns::CentralService
   include ::InstanceManagementConcerns::SandboxConcern
   include ::InstanceManagementConcerns::ApiNameGenerator
   include ::InstanceManagement::ConfigurationConcern

	self.table_name = "cmdb_ci_types"

   INDEXED_FIELD_TYPES = %w(default_product default_vendor default_domain default_asset_state default_mac_address default_serial_number default_health default_ip_address default_computer_ip_address default_uuid default_item_id default_imei_number).freeze
   SNMP_CI_TYPES_REF_IDS = [CI_TYPES[:printer], CI_TYPES[:router], CI_TYPES[:switch], CI_TYPES[:access_point], CI_TYPES[:firewall], CI_TYPES[:snmp]].freeze
   COMPUTE_CLOUD_REF_IDS = [CI_TYPES[:compute_azure_vm], CI_TYPES[:compute_aws_vm], CI_TYPES[:compute_gcp_vm], CI_TYPES[:compute_vmware_vcenter_vm], CI_TYPES[:compute_vmware_vcenter_host], CI_TYPES[:compute_host], CI_TYPES[:compute_node], CI_TYPES[:compute_aws_node]].freeze
   UNCERTAIN_CI_TYPES_REF_IDS = [CI_TYPES[:snmp], CI_TYPES[:other_devices]].freeze

   attr_accessor :enable_disable_recursively, :skip_parent_visibility
   before_validation :set_name, on: %i[create]
   before_save :restrict_custom_type, :change_child_ci_types, :remove_from_asset_association_support_portal_config, :remove_from_asset_association_agent_portal_config, if: :disabled_changed?
   before_create :check_parent_visibility, :check_ancestry_depth, :check_root_level_ci_type_availability, :check_ref_id
   before_destroy :check_visible_ci_type_count, :find_associations, :delete_workflows

	belongs_to_account
	has_many :ci_type_fields, -> { where(deleted: false).order(:position) }, class_name: "Cmdb::CiTypeField", dependent: :destroy
   has_many :all_ci_type_fields, -> { includes(:picklist_values).order(:position) }, class_name: "Cmdb::CiTypeField", dependent: :destroy
   
   has_many :config_items, class_name: "Cmdb::ConfigItem"#, dependent: :destroy
   has_many :nested_fields, through: :ci_type_fields
   has_many :products, class_name: "Itil::Product"#, dependent: :destroy

	validates_presence_of :label
   validates_uniqueness_of :name, scope: [:account_id], case_sensitive: false, message: Proc.new { "^#{I18n.t('admin.workflow.name_taken')}" }

   has_ancestry(cache_depth: true)

   scope :visible, -> { where(disabled: false) }

   after_commit :clear_cache
   after_commit :clear_ci_types_memcache, on: :create
   after_commit :check_and_update_indices, on: :update

   central_publishable central_target: :ci_type, blueprint: Asset::CiTypeBlueprint
   handle_sandbox_operation
   populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) } # using name as it is since name supports non-english value as well

   alias_attribute :configuration_label, :label

   class << self
      %W(hardware computer laptop vmware_server cloud aws ec2 rds ebs server services aws_s3_bucket compute_aws_vm compute_azure_vm compute_vmware_vcenter_vm compute_vmware_vcenter_host compute_gcp_vm compute_aws_node).each do |ci_type|
         define_method("#{ci_type}") do
            self.find_from_cache({ref_id: Cmdb::CmdbConstants::CI_TYPES[ci_type.to_sym]})
         end
      end

      def software
         find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:software])
      end

      def consumable
         find_by(ref_id: Cmdb::CmdbConstants::CI_TYPES[:consumable])
      end

      def has_components? ref_id
         !((Asset::ComponentConstants::CONFIG_REF_IDS & path_ref_ids(ref_id)).empty?)
      end

      def components ref_id
         components = []
         if has_components? ref_id
            path_ref_ids(ref_id).each do |r_id|
               comp = Asset::ComponentConstants::COMP_KEY_BY_REF_ID[r_id]
               components.unshift(*comp) unless comp.blank?  
            end
            components.uniq! if components
         end
         components
      end

      def path_ref_ids ref_id
         path_ref_ids = [ref_id]  
         if ref_id
            (1..4).reverse_each do |level|
               break if (mod_result = ref_id % 10**(level*3)) == 0
               path_ref_ids << ref_id - mod_result
            end
         end
         path_ref_ids  
      end

      def ci_types_by_id_map
         ci_types_by_id_cache
      end
   end

    %w(printer router switch access_point firewall snmp computer compute_vmware_vcenter_host compute_vmware_vcenter_vm compute_azure_vm compute_aws_vm).each do |asset_type|
      define_method("type_of_#{asset_type}?") do
        ref_id.between?(CI_TYPES[asset_type.to_sym], Cmdb::CiType.max_ref_id(CI_TYPES[asset_type.to_sym]).to_i)
      end
    end

   def self.service_item_ci_types
      ci_type_subtree_with_ref_id([CI_TYPES[:hardware], CI_TYPES[:consumable]])
   end

   def self.product_ci_types
      ci_type_subtree_with_ref_id([CI_TYPES[:hardware], CI_TYPES[:software], CI_TYPES[:consumable]])
   end

   def self.ci_type_subtree_with_ref_id(ci_type_ref_ids)
      query = ci_type_ref_ids.map {|ref_id| "(ref_id >= #{ref_id} AND ref_id <= #{self.max_ref_id(ref_id).to_i})" }.join(" OR ")
      self.visible.where(query).order(:ref_id).to_a
   end

   def get_path_fields(field_array = [])
      self.path.includes(ci_type_fields: :nested_fields).each do |ci_type|
         field_array << { :id => ci_type.id, :ci_type_name => ci_type.label, :ci_field => ci_type.ci_type_fields }
      end
      field_array
   end

   def get_path_fields_all(field_array = [])
      #vel -  provide id,ci_type_name as select condition
      self.path.joins(:ci_type_fields).includes(ci_type_fields: [:nested_fields, {picklist_values: :sub_picklist_values}])
         .where("cmdb_ci_type_fields.col_type not in ('text','paragraph') or cmdb_ci_type_fields.col_type is null").each do |ci_type|
         field_array << { :id => ci_type.id, :ci_type_name => ci_type.label, :level => ci_type.ancestry_depth, :ci_field => ci_type.ci_type_fields }
      end
      field_array
   end

   def get_path_fields_with_condition(conditions, field_array = [])
      field_array = Cmdb::CiTypeField.includes([:ci_type,:nested_fields,:picklist_values]).where(account_id: account_id, deleted: false, ci_type_id: self.path_ids).order(:ci_type_id, :position)
      if conditions[:col_type].present? && conditions[:field_type_inclusions].present?
         field_array = field_array.where(["cmdb_ci_type_fields.col_type IN (?) OR cmdb_ci_type_fields.field_type IN (?)", conditions[:col_type], conditions[:field_type_inclusions]])
      elsif conditions[:col_type].present?
         field_array = field_array.where(col_type: conditions[:col_type])
      elsif conditions[:field_type_inclusions].present?
         field_array = field_array.where(field_type: conditions[:field_type_inclusions])
      end
      field_array = field_array.where(["cmdb_ci_type_fields.field_type NOT IN (?)", conditions[:field_type_exclusions]]) if conditions[:field_type_exclusions].present?
      field_array.group_by(&:ci_type_id).map {|key, value| { :id => key, :ci_type_name => value.first.ci_type.label, :ci_field => value } }
   end

   def path_field_objs(field_array = [])
      @path_field_objs ||= account.ci_type_fields.includes(:nested_fields).where(ci_type_id: self.path_ids, deleted: false).order("ci_type_id, position")
   end

  def all_level_fields
    @all_level_fields ||= account.ci_type_fields.includes(:nested_fields).where(ci_type_id: path_ids).order('ci_type_id, position')
  end

   def fetch_subtree_ci_items
      account.config_items.active.where(ci_type_id: self.subtree_ids).includes([:ci_type, :user, :department])
   end

   def fetch_subtree_ci_items_per_page(page=1,per_page =30,search_term=nil,usage_type=nil)
      conditions = search_term.present? ? ["ci_type_id in (?) and name like ?", self.visible_subtree_ids, "%#{search_term}%"] : ["ci_type_id in (?)", self.visible_subtree_ids]
      if usage_type.present?
         conditions[0] << " and usage_type = ?"
         conditions << usage_type
      end
      account.config_items.permissible(User.current).active.where(conditions).includes([:ci_type, :user, :department, :sources, :source_mappings]).paginate(page: page, per_page: per_page)
   end

   def fetch_item(field_type, value)
      return nil if value.blank?
      field = self.root.ci_type_fields.find_by(field_type: field_type)
      fetch_ci field, value
   end

   def fetch_ci(field, value)
      return nil if field.nil? || value.nil?
      ci = account.config_items.joins("inner join #{field.table_name} on cmdb_config_items.account_id = #{field.table_name}.account_id and cmdb_config_items.id = #{field.table_name}.config_item_id ")
         .where(ActiveRecord::Base.send(:sanitize_sql_array, ["cmdb_config_items.ci_type_id in (?) and #{field.table_name}.#{field.column_name} = ?", 
                     self.visible_subtree_ids, value])).readonly(false).first if field
      (ci.blank? ? nil : ci)
   end

   def as_json(options = {})
       return super(options) unless options[:tailored_json].blank?
       options[:except] = [:account_id, :is_default, :name, :ancestry, :ancestry_depth, :parent_ci_type, :ref_id]
       json_hsh = super options.merge(:root => 'ci_type')
   end

   # def fetch_os_fields
   #    ci_type_fields.select{|field|
   #       ["default_os", "default_os_version", "default_os_service_pack", "default_memory"].include?(field.field_type)}
   # end

   def find_in_parent(item_name)
      #currently this check is only for ci_types that comes under computer
      self.parent.config_items.where(alias_name: item_name).all if [CI_TYPES[:laptop], CI_TYPES[:desktop], CI_TYPES[:server]].include?(self.ref_id)
   end

   def is_uncertain_ci_type?
      UNCERTAIN_CI_TYPES_REF_IDS.include?(self.ref_id)
   end

   def cmdb_indexed_ci_type_fields
      @type_fields ||= account.ci_type_fields.visible.where(field_type: INDEXED_FIELD_TYPES, ci_type_id: self.path_ids)
   end

   def get_first_available_column_name(field_details)
    type = field_details[:col_type]
    fields = ci_type_fields.includes(:nested_fields).where(col_type: Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[type][0])
    used_columns = all_used_columns(fields)
    available_columns = Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[type][1] - used_columns
    available_columns.first
   end

  %W(hardware computer vmware_server aws ec2 rds ebs consumable aws_vm azure_vm vmware_vcenter_vm services virtual_machine cloud host vmware_vcenter_host compute_aws_vm compute_azure_vm compute_vmware_vcenter_vm compute_vmware_vcenter_host).each do |ci_type|
    define_method("is_#{ci_type}?") do
      ref_id.between?(CI_TYPES[ci_type.to_sym], (Cmdb::CiType.max_ref_id CI_TYPES[ci_type.to_sym]).to_i)
    end
  end

   def is_snmp?
      Cmdb::CiType.path_ref_ids(self.ref_id).any? { |rid| SNMP_CI_TYPES_REF_IDS.include?(rid) }
   end

   def compute_cloud?
     Cmdb::CiType.path_ref_ids(ref_id).any? { |rid| COMPUTE_CLOUD_REF_IDS.include?(rid) }
   end
   
   def unique_field
      return Cmdb::CiType.ec2_unique_field(account) if is_ec2?
      return Cmdb::CiType.rds_unique_field(account) if is_rds?
      return Cmdb::CiType.ebs_unique_field(account) if is_ebs?  
   end

   def self.ec2_unique_field(account)
      account.cmdb_fields_from_cache[:default_instance_id]
   end

   def self.rds_unique_field(account)
      account.cmdb_fields_from_cache[:default_instance_name]
   end

   def self.ebs_unique_field(account)
      account.cmdb_fields_from_cache[:default_volume_id]
   end

   def get_product_list 
      products_list = account.itil_products.select("itil_products.name,itil_products.id").where(["itil_products.category_id = ? and itil_products.status != ?",self.root_id, Itil::Product::STATUS_KEYS_BY_TOKEN[:retired]])
   end

   def parent_disabled?
      self.parent.try(:disabled)
   end

   def only_visible_ci_type?
      return false if self.parent_ci_type?
      ci_types = self.class.find_from_cache(:all)
      #Differnce in first three digits in ref_id confirms other ci_types in root level are visible
      ci_types.first.ref_id.to_s[0..2].eql? ci_types.last.ref_id.to_s[0..2]
   end

   def enable_ancestors
      self.path_ids.each do |id| 
        type_obj = Cmdb::CiType.find(id) #TODO - can be cached
        type_obj.update_attribute(:disabled, false) if type_obj.disabled
      end
      self.disabled = false
   end

   def disable_subtree
    self.visible_subtree.each do |type|
      type.update_attribute(:disabled, true)
    end
    return true
   end

   def enable_subtree
    self.subtree_ids.each do |id| 
      Cmdb::CiType.find(id).update_attribute(:disabled, false) 
    end
    return true
   end

   def check_visible_ci_type_count
      unless self.disabled
         if only_visible_ci_type?
            errors.add(:base, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('cmdb.last_visible_ci_type_delete_error')))
            throw(:abort)
         end
      end   
   end 

   def disable
      subtree_ids = self.visible_subtree_ids
      association = "#{I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('search.config_items'))}/#{I18n.t('itil.ci_type.products')}" if asset_prod_asso_present?(subtree_ids)
      if catalog_item_asso_present?(subtree_ids)
         association = association ? "#{association}/#{I18n.t('itil.ci_type.catalog_items')}" : I18n.t('itil.ci_type.catalog_items')
      end 
      errors.add(:disable, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("itil.ci_type.ci_type_association_err"), association: association)) and return false if association
      errors.add(:disable, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("itil.ci_type.last_asset_type_error"))) and return false if only_visible_ci_type?
      errors.add(:disable, I18n.t("itil.ci_type.not_allowed")) and return false if parent_disabled?
      disable_subtree
      delete_workflows
   end 

   def remove_from_asset_association_support_portal_config # Deletes the level field configured in configs
      return unless disabled
      %w[ticket change].each do |module_name|
         subtree_ids = visible_subtree_ids
         subtree_ids.push(id)
         config = Account.current.configs.send("#{module_name}_asset_fields")&.config
         configured_fields = config&.dig(:asset_association_fields)
         if configured_fields.present?
            type_field_ids = configured_fields.map { |f| f[:type_field_id] }.compact
            disabled_ci_type_field_ids = Account.current.ci_type_fields.where(["id in (?) and ci_type_id in (?)", type_field_ids, subtree_ids]).ids
            if disabled_ci_type_field_ids.present?
               config[:asset_association_fields] = configured_fields.reject { |field| disabled_ci_type_field_ids.include?field[:type_field_id] }
               Account.current.configs.send("#{module_name}_asset_fields").update(config: config)
            end
         end
      end
   end

  def remove_from_asset_association_agent_portal_config
    return unless disabled
    type_fields_id = Account.current.ci_type_fields.where(['ci_type_id in (?)', visible_subtree_ids.push(id)]).ids
    SidekiqWorker.enqueue(Cmdb::UpdateAssetAssociationFilterViews, {ids_to_be_removed: type_fields_id})
  end

   def enable
      self.errors.add(:enable, I18n.t("itil.ci_type.not_allowed")) and return false if parent_disabled?
      enable_subtree
   end 
      
   def asset_prod_asso_present?(subtree_ids)
      account.config_items.where(ci_type_id: subtree_ids).first || account.itil_products.where(ci_type_id: subtree_ids).first
   end 

   def catalog_item_asso_present?(subtree_ids)
      (account.features_included?(:service_catalog) && is_hardware? && account.catalog_items.active.loaner.where(:ci_type_id => subtree_ids).first)
   end 

   def self.level_fields_mapping(ci_type_ids)
      ci_types = Cmdb::CiType.select(:id, :ancestry).where(['id in (?)', ci_type_ids])
      uniq_type_ids = Set.new
      ci_types.each do |r|
         uniq_type_ids.add(r.id)
         uniq_type_ids.merge(r.ancestry.split('/').map(&:to_i)) if r.ancestry
      end
      fields = Cmdb::CiTypeField.select('id, name, field_type, table_name, column_name, ci_type_id, position')
               .preload(:nested_fields).where(ci_type_id: uniq_type_ids.to_a, deleted: false).order('position')
      field_mapping = fields.each_with_object({}) do |field, hsh|
         hsh[field.ci_type_id] ||= []
         hsh[field.ci_type_id] << field.as_json(tailored_json: true)['ci_type_field']
         field.nested_fields.each { |nf| hsh[field.ci_type_id] << nf.as_json['nested_field'] } if field.nested_fields
      end
      ci_types.each_with_object({}) do |type, hsh|
         hsh[type.id] = []
         type.ancestry.split('/').each { |anc|  hsh[type.id].concat(field_mapping[anc.to_i] || []) } if type.ancestry
         hsh[type.id].concat(field_mapping[type.id]) if field_mapping[type.id]
      end
  end

   # Sandbox sync callbacks START
   def trigger_sb_post_create_callbacks
      clear_cache
      clear_ci_types_memcache
      publish_create_cmdb_ci_type_to_rabbitmq
   end

   def trigger_sb_pre_update_callbacks
      return unless disabled_changed?
      self.enable_disable_recursively = true
      change_child_ci_types
   end

   def trigger_sb_post_update_callbacks
      clear_cache
      check_and_update_indices
      publish_update_cmdb_ci_type_to_rabbitmq
   end

   def trigger_sb_central_changes
      collect_model_changes_v2
      push_to_central_v2
    end
   # Sandbox sync callbacks END

   # Sandbox validations START
   def trigger_create_validations
      # if parent ci type also newly added in sandbox, it will not be available in prod DB
      check_parent_visibility unless Account.current.ci_types.where(id: parent_id).first.nil?
   end
   # Sandbox validations END

  def self.level_field_attributes_permit_keys(ci_type_id)
    level_fields_mapping = level_fields_mapping(ci_type_id)[ci_type_id]
    level_fields_mapping&.each_with_object([]) do |field, arr|
      arr << field['name']
      next unless field['column_name'].start_with?('datetime')
      arr << "#{field['name']}_date"
      arr << "#{field['name']}_time"
    end
  end

  def type_of_default_first_level_cloud_type?
   return ref_id.between?(Cmdb::CiType::CI_TYPES[:virtual_machine], Cmdb::CiType.max_ref_id(Cmdb::CiType::CI_TYPES[:application_gateway]).to_i)
  end

  private

  def format_api_name
   trim_api_name(name.split('_')[0..-2].join('_'), length: 50)
  end

   def check_ancestry_depth
      if depth > 4
         errors.add(:base, I18n.t('cmdb.depth_limit'))
         throw(:abort)
      end
   end

   def clear_cache
      # Calling CiType cache class method.
      self.class.clear_from_cache
   end

   def clear_ci_types_memcache
      clear_ci_types_cache(self.account_id)
   end

   def check_and_update_indices
      update_ci_es_indices self if model_changes.include?(:label)
   end

   def all_used_columns(fields)
      fields.inject([]) do |result, field|
         result << field.column_name
         if field.field_type.to_sym == :nested_field
            result << field.nested_fields.map(&:column_name) 
         end
         result.flatten.compact
      end  || []
   end

   def check_ref_id
      current_account = (Account.current || self.account) 
      if self.ref_id.nil?
         parent_and_max = parent_and_max_ref_id current_account, self.parent_ci_type
         self.ref_id = increment_ref_id parent_and_max[:parent_ref_id], parent_and_max[:parent_max_ref_id]
      end
   end

   def check_root_level_ci_type_availability
      unless( self.parent_ci_type || self.is_default)
         cust_ci_types = custom_max_ref_id_and_count
         if cust_ci_types.count > 4
            errors.add(:base, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('cmdb.ci_type.custom_limit_exceeded')))
            throw(:abort)
         end
         self.ref_id = increment_custom_ref_id cust_ci_types.max_ref_id
      end
   end

   def check_parent_visibility
      return true if instance_variable_get('@cd_migration') # TODO to be removed along with cloud_discovery? ERM cleanup
      return true if skip_parent_visibility
      if parent_disabled?
         errors.add(:base, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('cmdb.add_ci_type_to_disabled_type_err')))
         throw(:abort)
      end
   end

   def restrict_custom_type
      if !self.root.is_default?
         errors.add(:base, I18n.t("itil.ci_type.not_allowed"))
         throw(:abort)
      end
   end

   def change_child_ci_types # to enable/disable child asset types recursively and to restrct callback looping 
         self.disabled? ? self.disable : self.enable if self.enable_disable_recursively 
   end 

   def find_associations
      subtree_ids = self.visible_subtree_ids
      association = I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type('search.config_items')) << "/" << I18n.t("itil.ci_type.products") if asset_prod_asso_present?(subtree_ids)
      if catalog_item_asso_present?(subtree_ids)
         association = association ? association<<"/"<<I18n.t("itil.ci_type.catalog_items") : I18n.t("itil.ci_type.catalog_items") 
      end 
      if association
         errors.add(:base, I18n.t(Asset::CiTypeToAssetType.ci_type_to_asset_type("itil.ci_type.ci_type_delete_err"), association: association))
         throw(:abort)
      end
   end 

   def delete_workflows
      SidekiqWorker.enqueue(DeleteWorkflows, {account_id: account.id, subtree_ids: visible_subtree_ids})
   end

   def set_name
      self.name ||= "#{label.strip().gsub(/\s/, '_').downcase}_#{Account.current.id.to_s}"
   end

   def config_module_type
     :AssetTypeConfiguration
   end
end
