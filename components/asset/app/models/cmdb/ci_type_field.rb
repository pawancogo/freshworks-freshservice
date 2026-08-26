# frozen_string_literal: true
class Cmdb::CiTypeField < ApplicationRecord
  include Cmdb::CmdbConstants
  include CustomFieldValue
  include Itil::SaveModelChanges
  include Itil::FactoryReports::SchemaChangePublisher
  include ::UtilityConcerns::CentralService
  include ::InstanceManagementConcerns::SandboxConcern
  include ::InstanceManagementConcerns::ApiNameGenerator
  include ::InstanceManagement::ConfigurationConcern

  xss_sanitize only: [:name,:label,:description], plain_sanitizer: [:name,:label,:description]
  self.table_name = "cmdb_ci_type_fields"
  serialize :field_options, Hash
  before_destroy :remove_deleted_fields_from_support_portal_config
  after_commit :remove_deleted_fields_from_agent_portal_config, on: :destroy
  after_commit :clear_cache, on: [:create, :update, :destroy]
  before_save :bo_lookup_params, if: Proc.new { !deleted && lookup_field? && bo_lookup? }

  belongs_to :ci_type, class_name: "Cmdb::CiType"
  belongs_to_account
  has_many :picklist_values, -> { order(:position) }, as: :pickable, class_name: 'Cmdb::PicklistValue', dependent: :destroy
  has_many :nested_fields, -> { where(deleted: false).order(:level) }, class_name: 'Cmdb::NestedField', dependent: :destroy
  has_many :all_nested_fields, -> { order(:level) }, class_name: 'Cmdb::NestedField', dependent: :destroy
  has_many :ci_type_field_values, class_name: 'Cmdb::CiTypeFieldValues', dependent: :destroy
  validates_length_of :name, :label, maximum: ApiConstants::MAX_LENGTH_STRING

  before_validation :populate_choices, unless: :lookup_field?

  validates_presence_of :label
  validates_uniqueness_of :name, scope: [:account_id , :ci_type_id ], case_sensitive: false
  validates_associated :ci_type_field_values, if: :state_field?
  validate :check_field_limit, on: :create, unless: :is_default_field?

  accepts_nested_attributes_for :picklist_values, allow_destroy: true
  scope :visible, -> { where(deleted: false) }
  scope :required_default_fields, -> { where(ci_type_id: [nil, 0], required: true) } # TO-DO: remove nil after ci_type_id migration from nil to 0

  concerned_with :asset_workflow
  include ::Cmdb::CiTypeField::AssetWorkflow
  
  central_publishable central_target: :ci_type_field, blueprint: Asset::CiTypeFieldBlueprint
  handle_sandbox_operation parent_module: 'cmdb/ci_type', parent_column: :ci_type_id
  populate_api_name api_name_generator: ->(instance) { instance.safe_send(:format_api_name) }

  alias_attribute :configuration_label, :label

  CHARACTER_FIELDS = (1..50).collect { |n| "string_ci_#{"%02d" % n}" }
  NUMBER_FIELDS = (1..10).collect { |n| "decimal_ci_#{"%02d" % n}" }
  DATE_FIELDS = (1..10).collect { |n| "datetime_ci_#{"%02d" % n}" }
  CHECKBOX_FIELDS = (1..5).collect { |n| "boolean_ci_#{"%02d" % n}" }
  TEXT_FIELDS = (1..10).collect { |n| "text_ci_#{"%02d" % n}" }
  INTEGER_FIELDS = (1..5).collect { |n| "integer_ci_#{"%02d" % n}" }
  BIGINTEGER_FIELDS = (1..10).collect { |n| "bigint_ci_#{"%02d" % n}" }
  LF_BIGINTEGER_FIELDS = (1..7).collect { |n| "lf_bigint_ci_#{"%02d" % n}" }

  FIELD_COLUMN_MAPPING = {
    "text"      => [["text","dropdown"], CHARACTER_FIELDS],
    "dropdown"  => [["text","dropdown"], CHARACTER_FIELDS],
    'lookup'    => ['dropdown', LF_BIGINTEGER_FIELDS],
    "number"    => ["number", NUMBER_FIELDS],
    "integer"   => ["integer", INTEGER_FIELDS],
    "bigint"    => ["bigint", BIGINTEGER_FIELDS],
    "checkbox"  => ["checkbox", CHECKBOX_FIELDS],
    "date"      => ["date", DATE_FIELDS],
    "paragraph" => ["paragraph", TEXT_FIELDS]
  }

  PREFIX_KEY_FIELDS = {'custom_lookup' => 'lf_'}.freeze

  def health_field?
    field_type.eql?("default_health")
  end

  class << self

    def asset_tag_options
      find_by(name: 'asset_tag')&.field_options || Cmdb::CmdbConstants::CI_DEFAULT_FIELDS["asset_tag"][:field_options]
    end

    def update_position(ci_type_id, offset)
      Cmdb::CiTypeField.where(ci_type_id: ci_type_id).find_each do |ci_type_field|
        ci_type_field.update(position: ci_type_field.position + offset)
      end
    end
  end

  def check_field_limit
    return true unless perform_validation_for_esm_sb?
    used_column_list = used_columns
    used_column_list.delete_at(used_column_list.index(column_name)) if column_name
    available_columns = Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[col_type][1] - used_column_list
    if available_columns.blank?
      errors.add(:base, I18n.t("custom_fields.limit_reached"))
      return
    end
    self.table_name = "cmdb_ci_level_#{ci_type.depth}_fields"
    return if column_name.present? && available_columns.include?(column_name)

    self.column_name = available_columns.first
  end

  def state_field?
     self.field_type.eql?("default_asset_state")
  end

  def dom_type
    FIELD_CLASS[field_type.to_sym][:dom_type]
  end

  def is_default_field?
    FIELD_CLASS[field_type.to_sym][:type] === :default
  end

  def is_preset_field
    field_type.start_with?("default_")
  end

  def field_name
    FIELD_CLASS[field_type.to_sym][:form_field] || name
  end

  def perform_validation_for_esm_sb?
    (Thread.current[:sandbox_sync] && Account.current.sandbox_assets?) || (Account.current.is_sandbox? && Workspace.multi_workspace_mode? && column_name.blank? && table_name.blank?)
  end

  def nested_field?
    self.field_type.eql?("nested_field")
  end

  def lookup_field?
    field_type.eql?("custom_lookup")
  end

  def bo_lookup?
    field_options[:data_source].to_s.starts_with?("bo_")
  end

  def bo_lookup_params
    field_options[:bo_id] = field_options[:data_source].split('_').last.to_i
  end

  def all_lookup_field?
    lookup_field?
  end

  def data_source
    return field_options[:data_source] if bo_lookup?
    field_options[:data_source].to_i
  end

  def data_source_name
    bo_lookup? ? data_source : LookupFields::Constants::DATA_SOURCES_TOKEN_BY_KEY[data_source]
  end

  def bo_id
    return unless bo_lookup?
    field_options[:bo_id]
  end

  def lookup_config_base_url
    "#{LookupFields::Constants::LOOKUP_LINK}?module=asset"
  end

  def lookup_condition_fields
    field_options[:conditions] || []
  end

  def as_json(options = {})
       return super(options) unless options[:tailored_json].blank?
       options[:except] = [:account_id, :column_name, :field_options, :field_type, :table_name, :col_type]
       json_hsh = super options.merge(:root => 'ci_type_field')
  end

  def to_mob_json(options = {})
       @ci_type = options[:ci_type]
       options[:tailored_json] = true
       options[:except] = [:account_id, :column_name, :field_options, :table_name, :col_type]
       options[:methods] = [:choices ,:dom_type,:nested_levels,:nested_choices]

       result = to_json options
       # result["item_field"] = result.delete "ci_type_field"   - not applicable
       result
  end

  def field_choices
    return nil unless generate_choices?
    (nested_field? ? nested_choices : choices)
  end

  # used by purchase order management's add_to_inventory ember module with private api call only.
  def field_choices_hash
    return Account.current.aws_accounts.map { |aws_acc| {label: aws_acc.name, value: aws_acc.id} } if aws_account_field?
    return Account.current.domains.map { |domain| { id: domain.id, value: domain.name } } if Current.private_api? && domain_field?
    return nil unless generate_choices?
    choices = process_field_type_choices
    if choices == {}
      choices = process_dom_type_choices
    end
    choices
  end

  def remove_deleted_fields_from_support_portal_config
    %w[ticket change].each do |module_name|
      config = Account.current.configs.send("#{module_name}_asset_fields")&.config
      configured_fields = config&.dig(:asset_association_fields)
      if configured_fields.present?
        config[:asset_association_fields] = configured_fields.reject { |field| id == field[:type_field_id] }
        Account.current.configs.send("#{module_name}_asset_fields").update(config: config)
      end
    end
  end

  def remove_deleted_fields_from_agent_portal_config
    SidekiqWorker.enqueue(Cmdb::UpdateAssetAssociationFilterViews, {ids_to_be_removed: [id]})
  end

  def clear_cache
    Account.current.clear_ci_type_fields_from_cache
  end

  def choices(params = {})
  #case field_type is used by mobile alone, case dom_type is used by web and mobile. Both cases are used in API v2.
    case field_type
      when "default_asset_state"
       return  ci_type_field_values.visible.collect { |c| [c.is_default ? I18n.t("ci_type_fields.asset_state.#{Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES[c.name]}") : c.name, c.state_id]}

      when "default_product"
        unless @ci_type.nil?
           products_list = @ci_type.get_product_list
           products_list = products_list.paginate(page: params[:page], per_page: params[:per_page]) if params[:page].present?
           return products_list.collect { |c| [c.name, c.id] }
        else
           return nil
        end

    when "default_aws_region"
      return Itil::AwsConstants::REGION_NAMES_BY_ID.to_a
    when 'default_health'
      return Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_KEY.map { |k, v| [I18n.t("ci_type_fields.health.#{v}"), k] }
    else
      static_choices = Account.current.itam_dynamic_dropdown? ? Asset::CloudDiscoveryDataConstants::CLOUD_FIELD_TYPES_TO_CHOICES : Asset::CloudDiscoveryDataConstants::CLOUD_FIELD_TYPES_TO_CHOICES.dup.merge!({ default_region: Asset::CloudDiscoveryDataConstants::REGIONS, default_cd_availability_zone: Asset::CloudDiscoveryDataConstants::AZ_LIST, default_cd_instance_type: Asset::CloudDiscoveryDataConstants::INSTANCE_TYPE_LIST, default_physical_subtype: Asset::CloudDiscoveryDataConstants::PHYSICAL_SUBTYPE })
      return static_choices[field_type.to_sym].map { |e| [e, e] } if static_choices.key?(field_type.to_sym)
    end

    case dom_type
      when "dropdown","dropdown_blank" then
        picklist_values.collect { |c| [c.value, c.value] }
      else
        []
    end
  end

  def choices=(c_attr)
    @choices = c_attr
  end

  def is_default_asset_state?
    self.field_type == "default_asset_state"
  end

  def populate_choices
    return unless @choices
    if("default_asset_state".eql?(self.field_type))
      @choices.each_with_index { |attr, position| update_field_values(attr.respond_to?(:to_unsafe_h) ? attr.to_unsafe_h : attr, position, 'cmdb', 'ci_type_field_values', 'state_id') }
    elsif field_options && field_options['static_choices'] == true
      return
    elsif(["dropdown_blank","dropdown"].include?(self.dom_type))
      run_through_picklists(@choices, picklist_values, self)
    end
  end

  def label
    self.is_default_field? ? I18n.t("ci_type_fields.#{self.field_type}") : read_attribute(:label)
  end

  def levels
    nested_fields.map{ |l| { :id => l.id, :label => l.label,
      :description => l.description, :level => l.level, :position => 1,
      :type => "dropdown" } } if field_type == "nested_field"
  end

  def level_three_present
    (nested_fields.last.level == 3) if field_type == "nested_field"
  end

  def nested_levels
    nested_fields.map{ |l| { :id => l.id, :label => l.label,
      :name => l.name, :level => l.level, :field_type => "nested_child",
      :column_name => l.column_name, :deleted => l.deleted } } if field_type == "nested_field"
  end

   def nested_choices
    self.picklist_values.includes({:sub_picklist_values => :sub_picklist_values}).collect { |c|
      [c.value, c.value, c.sub_picklist_values.collect { |sub_c|
            [sub_c.value, sub_c.value, sub_c.sub_picklist_values.collect { |i_c| [i_c.value,i_c.value] } ] }
      ]
    }
  end

  #NOTE: Added for CMDB Custom Reports -  Returns with special case in [picklist_id,picklist_value] format
  def nested_choices_with_special_case special_cases = []
    special_cases = special_cases.collect{ |default| Itil::PicklistValue.new(:value => "0" ,:id => default[0]) }
    (special_cases + self.picklist_values.includes(sub_picklist_values: :sub_picklist_values)).collect { |c|
      [c.id || "0", c.value, (special_cases + c.sub_picklist_values).collect { |sub_c|
            [sub_c.id || "0", sub_c.value, (special_cases + sub_c.sub_picklist_values).collect { |i_c| [i_c.id || "0", i_c.value] } ] }
      ]
    }
  end

  def nested_choices_hash
    hash = {}
    self.picklist_values.includes(sub_picklist_values: :sub_picklist_values).each do |level1|
      hash[level1.value] = level1.sub_picklist_values.each_with_object({}) do |level2, result|
        result[level2.value] = level2.sub_picklist_values.collect(&:value)
      end
    end
    hash
  end

  def field_choices_with_api_names
    # NOTE: ApiName is enabled only for state field since we are regenerating ids on field update other than state field
    return nested_choices if nested_field?
    return ci_type_field_values.order_by_position.collect { |c| [ c.api_name, c.name, c.is_default, c.deleted, c.state_id ] } if state_field?

    choices
  end

  def html_unescaped_choices(mod = nil)
    case dom_type
       when "dropdown","dropdown_blank" then
         picklist_values.includes(:sub_picklist_values).collect { |c| [CGI.unescapeHTML(c.value), c.value] }
       else
         []
     end
  end

  def schedule_reset_job
    delete_column_array = [self.column_name]
    self.nested_fields.each do |nf|
      delete_column_array << nf.column_name
    end
    SidekiqWorker.enqueue(NullifyCustomFields::CiType, { :ci_type_field_id => self.id, :col_array => delete_column_array,
      :dom_type => self.dom_type })
  end

  def state_values
    self.ci_type_field_values.visible.order_by_position.map {|state|
     { :state_id => state.state_id, :name => state.name, :deleted => state.deleted, :is_default => state.is_default }
   }
  end

  def parse_model_changes(_changes)
    _changes.delete(:table_name)
    _changes
  end


  # Sandbox sync callback
  def trigger_sb_post_callback
    trigger_sb_central_changes
    publish_schema_changes_to_factory_reports
  end

  def trigger_sb_central_changes
    collect_model_changes_v2
    push_to_central_v2
  end

  def im_required
    field_with_choices? ? true : false
  end

  def im_parent
    ci_type
  end

  private

  def used_columns(field_details = {})
    custom_fields = ci_type.all_ci_type_fields.includes(:all_nested_fields).where(col_type: Cmdb::CiTypeField::FIELD_COLUMN_MAPPING[col_type][0])
    custom_fields.inject([]) do |result, field|
        result << field.column_name
        if field.field_type.to_sym == :nested_field
          result << field.nested_fields.map(&:column_name)
          field_details[:deleted] = true if field.nested_fields.map(&:deleted).include?(true)
        end
        field_details[:deleted] = true if field.deleted
        result.flatten.compact
     end || []
  end

  def process_field_type_choices
    case field_type
    when "default_asset_state"
      return ci_type_field_values.visible.collect do |c|
        label = c.is_default ? I18n.t("ci_type_fields.asset_state.#{Cmdb::CmdbHelper::DEFAULT_CI_ASSET_STATES[c.name]}") : c.name
        {label: label, value: c.state_id.to_s}
      end
    when "default_product"
      return nil if @ci_type.nil?
      products_list = @ci_type.get_product_list
      products_list = products_list.paginate(page: params[:page], per_page: params[:per_page]) if params[:page].present?
      return products_list.collect { |c| {label: c.name, value: c.id} }
    when "default_aws_region"
      return Itil::AwsConstants::REGION_NAMES_BY_ID.map { |value, label| {label: label, value: value} }
    when 'default_health'
      return Cmdb::CmdbHelper::HEALTH_TYPE_OPTIONS_BY_VALUE.map { |k, v| [I18n.t("ci_type_fields.health.#{v}"), k.to_s.titleize] }
    else
      static_choices = Account.current.itam_dynamic_dropdown? ?  Asset::CloudDiscoveryDataConstants::CLOUD_FIELD_TYPES_TO_CHOICES : Asset::CloudDiscoveryDataConstants::CLOUD_FIELD_TYPES_TO_CHOICES.dup.merge!({ default_region: Asset::CloudDiscoveryDataConstants::REGIONS, default_cd_availability_zone: Asset::CloudDiscoveryDataConstants::AZ_LIST, default_cd_instance_type: Asset::CloudDiscoveryDataConstants::INSTANCE_TYPE_LIST, default_physical_subtype: Asset::CloudDiscoveryDataConstants::PHYSICAL_SUBTYPE })
      return static_choices[field_type.to_sym].map { |e| {label: e, value: e} } if static_choices.key?(field_type.to_sym)
    end
    {}
  end

  def generate_choices?
    (Cmdb::CmdbHelper::DROPDOWN_COL_TYPES.include?(col_type) || Cmdb::CmdbHelper::INTEGER_COL_TYPE_FIELDS_WITH_CHOICES.include?(field_type)) && !Cmdb::CmdbHelper::DROPDOWN_IGNORED_FIELDS.include?(field_type)
  end

  def aws_account_field?
    field_type.eql?('default_aws_account')
  end

  def domain_field?
    field_type.eql?('default_domain')
  end

  def process_dom_type_choices
    choices = []
    case dom_type
    when "dropdown", "dropdown_blank" then
      if nested_field?
        picklist_values.includes(sub_picklist_values: :sub_picklist_values).each do |level1|
          arr = []
          level1.sub_picklist_values.each_with_object({}) do |level2, result|
            result[:id] = level2.value
            result[:value] = level2.value
            result[:nested_options] = level2.sub_picklist_values.collect { |c| {id: c.value, value: c.value} }
            arr.append(result.clone)
          end
          choices.append({id: level1.value, value: level1.value, nested_options: arr})
        end
        choices
      else
        picklist_values.collect { |c| {label: c.value, value: c.value} }
      end
    else
      {}
    end
  end

  def config_module_type
    :AssetTypeFieldConfiguration
  end

  def field_with_choices?
    (Cmdb::CmdbHelper::DROPDOWN_COL_TYPES.include?(col_type) || field_type == 'default_asset_state') && !Cmdb::CmdbHelper::DROPDOWN_IGNORED_FIELDS.include?(field_type)
  end

  def format_api_name
    [ci_type&.api_name, trim_api_name(name.split('_')[0..-2].join('_'), length: 58)].compact.join(API_NAME_MODULE_SEPARATOR)
  end
end
