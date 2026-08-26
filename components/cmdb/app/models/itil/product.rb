class Itil::Product < ApplicationRecord

  include Asset::CiTypeToAssetType
  include Contract::ContractConstants
  include Cmdb::CmdbHelper
  include Search::ElasticSearchIndex
  include Itil::SaveModelChanges
  include ::UtilityConcerns::CentralService
  include ::InstanceManagementConcerns::SandboxConcern
  include ::Cmdb::AssociatedAssetIndicesUpdater
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern
  include ::SearchConcerns::Esv2CentralSync

	self.table_name = "itil_products"
	belongs_to_account
	unhtml_it :description
  xss_sanitize :only => [:description_html,:name,:manufacturer],  :html_sanitize => [:description_html], :plain_sanitizer => [:name,:manufacturer]
  belongs_to :product_type, :class_name => "Itil::ProductType"
  belongs_to :depreciation, :class_name => "Cmdb::Finance::Depreciation"

  before_destroy :check_for_assoc_ci, :check_for_contract , :check_for_catalog_items
  after_destroy :update_purchase_order_items

	has_many :product_vendors, :class_name => "Itil::ProductVendor", :dependent => :delete_all
	has_many :vendors, :class_name => "Itil::Vendor", :through => :product_vendors

  belongs_to :ci_type, :class_name => "Cmdb::CiType"

  has_many :contracts, :class_name => "Cmdb::Contract"

  alias_attribute :configuration_label, :name

  validates_uniqueness_of :name, scope: :account_id, case_sensitive: false, message: Proc.new { "^#{I18n.t('admin.workflow.name_taken')}" }
  validates_presence_of :ci_type_id

  before_save :set_category_id, :if => :ci_type_id_changed?
  before_save :assign_acq_mode_and_status, :validate_depreciation

  before_update :ci_type_change_allowed?, :if => :ci_type_id_changed?

  after_commit ->(obj) { obj.send_to_esv2 }, on: [:update, :create]
  after_commit ->(obj) { obj.send_to_esv2_worker("destroy") }, on: :destroy

  central_publishable central_target: :product, blueprint: Cmdb::ProductBlueprint
  handle_sandbox_operation
  populate_api_name api_name_generator: ->(instance) { api_name_formator(instance.name) }

	STATUSES = [
                   [ :production, I18n.t('itil.product.status.production') ,  1 ],
                   [ :pipeline,   I18n.t('itil.product.status.pipeline'),        2 ],
                   [ :retired, I18n.t('itil.product.status.retired') , 3 ]
               ]

   STATUS_OPTIONS = STATUSES.map { |i| [i[1], i[2]] }
   STATUS_NAMES_BY_KEY = Hash[*STATUSES.map { |i| [i[2], i[1]] }.flatten]
   STATUS_KEYS_BY_TOKEN = Hash[*STATUSES.map { |i| [i[0], i[2]] }.flatten]

   MODES = [
             [ :buy,   I18n.t('itil.product.mode.buy'),        1 ],
             [ :lease, I18n.t('itil.product.mode.lease') ,  2 ],
             [ :both, I18n.t('itil.product.mode.both') , 3 ]
          ]

   MODE_OPTIONS = MODES.map { |i| [i[1], i[2]] }
   MODE_NAMES_BY_KEY = Hash[*MODES.map { |i| [i[2], i[1]] }.flatten]
   MODE_KEYS_BY_TOKEN = Hash[*MODES.map { |i| [i[0], i[2]] }.flatten]

  def assets(page = 1, show_deleted = false)
    condition = show_deleted ? "or" : "and"
    asset_state_selector = is_hardware? ? "#{Cmdb::CiLevel_0Field.asset_state_field} as asset_state_id, " : ""
    order = 'cmdb_config_items.id desc'
    if is_software?              
      conditions = ["(cmdb_config_items.deleted = ? #{condition} cmdb_config_items.disabled = ?) AND 
          cmdb_config_items.trashed = false AND cmdb_ci_level_0_fields.roots_ref_id = ? AND 
          cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.product_field} = ? 
          AND cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.installed_machine_field} IS NOT NULL", 
          show_deleted,show_deleted,root_ref_id,self.id]
      contract_ids = self.contracts.pluck(:id)

      joins =  "INNER JOIN cmdb_ci_level_0_fields ON cmdb_config_items.id = cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.installed_machine_field} 
                AND cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id"
               
      selects = "cmdb_config_items.* , 
                cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.audit_date_field} as last_audit_date"

    else      
        conditions = ["(cmdb_config_items.deleted = ? #{condition} cmdb_config_items.disabled = ?) AND 
          cmdb_config_items.trashed = false AND cmdb_config_items.roots_ref_id = ? AND 
          cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.product_field} = ?", 
          show_deleted,show_deleted,root_ref_id,self.id]

        joins = "INNER JOIN cmdb_ci_level_0_fields ON cmdb_config_items.id = cmdb_ci_level_0_fields.config_item_id 
                   AND cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id"

        selects = "#{Cmdb::CiLevel_0Field.expiry_date_field} as expiry_date, #{Cmdb::CiLevel_0Field.product_field},   #{asset_state_selector} cmdb_config_items.id, cmdb_config_items.*"
    end

    account.config_items.permissible(User.current).exclude_archived_ws.preload(:user, :department).where(ActiveRecord::Base.send(:sanitize_sql_array, conditions)).joins(ActiveRecord::Base.send(:sanitize_sql_array, joins))
      .select(selects).order(order).paginate(per_page: 20, page: page)
  end


   def count_assets
    account.config_items.where(["cmdb_config_items.trashed = false and cmdb_config_items.roots_ref_id = ? and 
      cmdb_ci_level_0_fields.#{Cmdb::CiLevel_0Field.product_field} = ?", root_ref_id, self.id])
      .exclude_archived_ws
      .joins("INNER JOIN cmdb_ci_level_0_fields on cmdb_config_items.id = cmdb_ci_level_0_fields.config_item_id and cmdb_config_items.account_id = cmdb_ci_level_0_fields.account_id")
      .count()
   end

   def ci_fields
    spec_conditions = ( is_hardware? ? "or field_type in ('#{hardware_fields}')" : (
                        is_software? ? "or field_type in ('#{software_fields}')" : ""))

      fields = account.ci_type_fields.includes([:nested_fields,:ci_type]).where(["(cmdb_ci_type_fields.required = true #{spec_conditions}) and 
        cmdb_ci_type_fields.field_type != 'default_product' and cmdb_ci_type_fields.deleted = false and cmdb_ci_type_fields.ci_type_id in (?)", path_ids])
        .order("ci_type_id, position")
      fields_hash = {}
      default_fields = required_default_fields_name
      default_fields.delete("ci_type")
      default_fields.each do |field| 
        field_hsh = Cmdb::CmdbConstants::CI_DEFAULT_FIELDS.deep_dup[field].except(:category, :field_choices)
        field_hsh["name"] = field
        field_hsh["required"] = true 
        field_obj = account.ci_type_fields.build(field_hsh)
        (fields_hash["default_fields"] ||= []) << field_obj
      end
      fields.each { |field| (fields_hash[field.ci_type.label] ||= []) << field }
      fields_hash
   end

   def has_ci?
      check_for_ci root_ref_id
   end

   def root_ref_id
      @ref_id ||= Cmdb::CiType.find_from_cache({id: self.category_id}).ref_id
   end

  def is_hardware?
    self.root_ref_id == Cmdb::CmdbConstants::CI_TYPES[:hardware]
  end

  def is_software?
    self.root_ref_id == Cmdb::CmdbConstants::CI_TYPES[:software]
  end

  def is_consumable?
    self.root_ref_id == Cmdb::CmdbConstants::CI_TYPES[:consumable]
  end

  # Sandbox Sync related callbacks starts here
  def trigger_sb_post_create_callbacks
    send_to_esv2
  end

  def trigger_sb_post_update_callbacks
    send_to_esv2
  end

  def trigger_sb_post_delete_callbacks
    trigger_sb_central_changes
    send_to_esv2_worker('destroy')
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end
  # Sandbox Sync related callbacks ends here

  def to_esv2_json
    as_json(root: false, tailored_json: true, only: [:account_id, :name, :status, :acq_mode, :depreciation_id, :created_at, :updated_at, :category_id, :ci_type_id]).to_json
  end

  def self.search(account_id, search_string, page, uuid = nil, per_page = 30, ar_results = false)
    per_page = per_page ? per_page.to_i : 100
    page = page ? page.to_i : 1
    exact_match = SearchUtil.es_exact_match?(search_string)
    search_term = exact_match ? SearchUtil.es_filter_exact(search_string) : search_string
    params = {
        search_term: search_term,
        account_id: account_id,
        request_id: uuid || UUIDTools::UUID.timestamp_create.hexdigest,
        size: per_page,
        offset: per_page * (page.to_i - 1),
        sort_by: "created_at",
        sort_direction: "desc",
        from: per_page * (page.to_i - 1)
    }
    results = Search::V2::QueryHandler.new({
                                     account_id:   account_id,
                                     context:      "name_auto_complete",
                                     exact_match:  exact_match,
                                     es_models:    { "product" => { model: "Itil::Product" } },
                                     current_page: page,
                                     offset:       per_page * (page.to_i - 1),
                                     types:        ["product"],
                                     es_params:    params
                                 }).query_results
    if results.empty?
      Itil::Product.where(["name LIKE (?) ", "#{search_term}%"])
    else
      ar_results ? Itil::Product.where(id: results.map(&:id)) : results
    end
  end

  def collect_properties_v2(options = {})
    params = super(options)
    # added for auditlog global filter in workspaces
    params[:central_properties][:workspace_filter] ||= Workspace::GLOBAL_WORKSPACE_DISPLAY_ID
    params
  end

   private

   def assign_acq_mode_and_status
      self.acq_mode = Itil::Product::MODE_KEYS_BY_TOKEN[:both] if self.acq_mode.blank?
      self.status ||= STATUS_KEYS_BY_TOKEN[:production]
   end

   def set_category_id
      self.category_id = self.ci_type.root_id
   end

   def validate_depreciation
    if depreciation_id && category_id != account.ci_types.hardware.id
      errors.add(:base, I18n.t('itil.product.depreciation_msg'))
      throw(:abort)
    end
   end

  def check_for_contract
    unless contracts.empty?
      errors.add(:base, I18n.t('itil.product.delete_contract_error', product_name: name))
      throw(:abort)
    end
  end

   def check_for_assoc_ci
      if has_ci?
        errors.add(:base, I18n.t(ci_type_to_asset_type('itil.product.delete_issue'), product_name: name))
        throw(:abort)
      end
   end

   def check_for_catalog_items
    if (account.features_included?(:service_catalog) && account.catalog_items.active.loaner.where(product_id: id).first)
      errors.add(:base, I18n.t('itil.product.delete_issue_catalog_items', product_name: name))
      throw(:abort)
    end
   end

  def update_purchase_order_items
    Pom::PurchaseOrderItem.where(item_id: id, item_type_id: 1).update_all({item_type_id: 3, item_id: nil})
  end

   def check_for_ci arg
      ci = account.ci_level_0_fields.where(["roots_ref_id = ? and #{Cmdb::CiLevel_0Field.product_field.to_s} = ?", arg, self.id]).first
   end

  def ci_type_change_allowed?
    if category_id != category_id_was
      errors.add(:base, I18n.t(ci_type_to_asset_type('itil.product.ci_type_issue'), product_name: name))
      throw(:abort)
    end
  end

  def path_ids
    self.ci_type.path_ids
  end


  def hardware_fields
    [:default_warranty, :default_acquisition_date, :default_warranty_expiry_date, :default_cost].join("','")
  end

  def software_fields
    [:default_installation_date, :default_license_validity, :default_license_expiry_date, :default_cost].join("','")
  end

  def config_module_type
    :ProductConfiguration
  end

  def push_to_central_v2?
    !update_with_empty_changes?
  end

  def update_with_empty_changes?
    central_v2_operation.eql?(:update) && @central_changes.blank?
  end

  def check_model_changes?
    true
  end
end
