# frozen_string_literal: true
module Asset::AssetConstants
  INDEX_FIELDS = %w(query include trashed source search filter).freeze
  INDEX_FILTER_FIELDS = %w(asset_type_id asset_state location_id).freeze
  TICKET_FILTER_FIELDS = %w(filter_type ticket_id ci_type_id search_term requester_id source)
  FULFILL_FILTER_FIELDS = %w(filter_type ticket_id product_id ci_type_id search_term)
  LOANER_FILTER_FIELDS = %w(filter_type ticket_id search_term)
  FULFILL_ORDER_BY = %w(created_at) # name, ci_type_label, location_name, used_by, department_name can also be supported if required.
  FETCH_ASSETS_ORDER_BY = %w(created_at) # name, ci_type_label, location_name, used_by, department_name can also be supported if required.
  DEFAULT_FULFILL_ORDER_BY = 'created_at'
  DEFAULT_FULFILL_ORDER_TYPE = 'asc'
  SHOW_FIELDS = %w(include).freeze
  REQUESTS_FIELDS = %w(request_type).freeze
  TYPE_FIELDS = %w(type).freeze
  ASSETS_DELETE_FIELD = 'ids'
  MOBILE_API_FIELDS = %w(association).freeze
  HIERARCHY_FIELDS = %w(asset_type_id).freeze # used for hierarchy endpoint for mobile
  # The number of results per_page is constant from search side, so it is not configurable from API.
  EXCLUDED_FIELDS_FOR_FILTER_V1 = %w(per_page search filter).freeze
  EXCLUDED_FIELDS_FOR_SEARCH_WITH_FILTER = %w(per_page order_by order_type)
  MAX_PAGE_FOR_SEARCH = 40
  MAX_PAGE_FOR_SEARCH_V2 = 100 # adding this constant to allow pagination till 100th page for filter assets through API v2 based on feature presence
  DEFAULT_ORDER_BY = :display_id
  DEFAULT_ORDER_TYPE = :desc
    ORDER_BY = %w(id created_at updated_at name).freeze
    SELECT_FIELDS = [ :id, :display_id, :name, :description, :ci_type_id, :impact, :author_type,
      :usage_type, :asset_tag, :user_id, :department_id, :location_id, :agent_id, :group_id, :assigned_on, :is_discovery_enabled, :created_at,
      :updated_at, :end_of_life, :workspace_id].freeze
  COMPONENT_FIELDS = [ :component_type, :component_data ].freeze
    API_FIELD_MAPPING = { ci_type_id: :asset_type_id, level_field_attributes: :type_fields, mkp_app_ids: :source_asset_ids }.freeze
    API_FIELD_MAPPING_INVERT = { asset_type_id: :ci_type_id, type_fields: :level_field_attributes, source_asset_ids: :mkp_app_ids }.freeze
    BUSINESS_IMPACT_OPTIONS = Cmdb::CmdbHelper::BUSINESS_IMPACT_OPTIONS.collect(&:first).freeze
    USAGE_TYPE_OPTIONS = Cmdb::CmdbHelper::USAGE_TYPE_OPTIONS.collect(&:first).freeze
    DEFAULT_FIELDS = %w(name description ci_type_id impact usage_type asset_tag user_id user_email department_id location_id agent_id group_id assigned_on attachments end_of_life).freeze
    FINANCE_FIELDS = %w(depreciation_id salvage).freeze
    ATTRIBUTES_TO_BE_STRIPPED = %w(name description asset_tag impact usage_type).freeze
    DEPRECIATION_SALVAGE_REQUIRED_FIELDS = %w[default_cost default_acquisition_date].freeze
    TYPE_FIELDS_TO_VALIDATE = %w[default_product default_vendor default_asset_state default_aws_account default_aws_region default_warranty_expiry_date].freeze
    ASSET_ASSOCIATIONS = { 'configitem' => { model: 'Cmdb::ConfigItem' } }.freeze
    TYPE_TO_MODEL_CLASS_MAPPING = { 'archived_ticket': 'Helpdesk::ArchivedDB::Ticket', 'ticket': 'Helpdesk::Ticket', 'change': 'Itil::Change' }
    SIDE_LOADING = %w(type_fields source_asset_ids).freeze
    MKP_APP_IDS = %i(intune_id automox_id airwatch_id).freeze
    FILTER_TYPE = %w(ticket_filter loaner_filter fulfill_filter).freeze
    TYPE_FIELDS_PRELOAD = [:cmdb_ci_level_0_field, :cmdb_ci_level_1_field, :cmdb_ci_level_2_field, :cmdb_ci_level_3_field, :cmdb_ci_level_4_field, :ci_type].freeze
    COLTYPE_VS_DATATYPE = {
      bigint: {custom_numericality: { only_integer: true, ignore_string: :allow_string_param, greater_than: Cmdb::CmdbConstants::MIN_BIGINT_VAL, less_than: Cmdb::CmdbConstants::MAX_BIGINT_VAL, custom_message: :min_max_exceeded, message_options: { min_value: Cmdb::CmdbConstants::MIN_BIGINT_VAL + 1, max_value: Cmdb::CmdbConstants::MAX_BIGINT_VAL - 1 } }},
      text: {data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 0, message: :too_long_too_short }},
      paragraph: {data_type: { rules: String }},
      dropdown: {data_type: { rules: String }, custom_length: { maximum: ApiConstants::MAX_LENGTH_STRING, minimum: 0, message: :too_long_too_short }},
      number: {custom_numericality: { only_integer: false, ignore_string: :allow_string_param, greater_than: Cmdb::CmdbConstants::MIN_DECIMAL_VAL, less_than: Cmdb::CmdbConstants::MAX_DECIMAL_VAL, custom_message: :min_max_exceeded, message_options: { min_value: Cmdb::CmdbConstants::MIN_DECIMAL_VAL + 0.01, max_value: Cmdb::CmdbConstants::MAX_DECIMAL_VAL - 0.01 } }},
      integer: {custom_numericality: { only_integer: true, ignore_string: :allow_string_param, greater_than: Cmdb::CmdbConstants::MIN_INT_VAL, less_than: Cmdb::CmdbConstants::MAX_INT_VAL, custom_message: :min_max_exceeded, message_options: { min_value: Cmdb::CmdbConstants::MIN_INT_VAL + 1, max_value: Cmdb::CmdbConstants::MAX_INT_VAL - 1 } }},
      checkbox: {data_type: { rules: 'Boolean', ignore_string: :allow_string_param }},
      date: {date_time: { allow_nil: true } }
    }.deep_freeze
    EXCLUDED_FIELD_TYPES_FOR_VALIDATIONS = %w(default_asset_state default_domain).freeze
    IMPACTED_SERVICES_DEFAULT_MAX_RESULT_COUNT = 25
  WF_OPERATORS = %w(is is_in is_greater_than is_less_than is_less_than_or_equal is_greater_than_or_equal).freeze
  WORKSPACE_FIELD = 'workspace_id'
  D42_API_FIELDS = %w(device42_id)
  D42_API_TYPE_FIELDS = [{product: [:name, :manufacturer]}]

    def self.default_fields
      default_fields = DEFAULT_FIELDS.dup
      default_fields.insert(1, 'workspace_id')
      default_fields
    end

    def self.select_fields
      SELECT_FIELDS
    end
end
