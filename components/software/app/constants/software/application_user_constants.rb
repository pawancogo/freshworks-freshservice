# frozen_string_literal: true

module Software::ApplicationUserConstants

  MAX_ALLOWED_USER = 100

  DEFAULT_FIELDS = %w(user_id license_id allocated_date first_used last_used sources source)
  DEFAULT_PRIVATE_SPECIFIC_FIELDS = %w(usage_data)
  ADDITIONAL_DATA_FIELDS = [:last_sync_date, usage: [:key, :value, :metric ]]
  DEFAULT_CREATE_FIELDS = (DEFAULT_FIELDS + ['user_email']).freeze
  BULK_ACTION_FIELDS = %w(user_ids)
  BULK_ACTION_CHANNEL_FIELDS = %w(user_emails source)
  PARENT_RESOURCE = %w(application_id)
  INDEX_API_FILTER_FIELDS = %w(view_name filter search_term)
  USER_APP_PARAMS = %w(user_id app_status_id)

  API_FIELD_MAPPING = { license_id: :contract_id }

  SEARCH_FIELDS = %w(name emails).freeze
  SEARCH_FIELDS_NEW = %w(name emails department source state contract).freeze

  # Order By
  APP_USERS_ORDER_BY = %w(allocated_date first_used last_used created_at usage_data).freeze
  DEFAULT_ORDER_BY = 'created_at'

  # Order Type
  DEFAULT_ORDER_TYPE = :desc
  DEFAULT_USAGE_DAYS = 60
  DEFAULT_USAGE_DATE_FORMAT = '%Y-%m-%d'

  DI_SOFTWARE = YAML.load_file(Rails.root.join('config/cmdb_application_users.yml'))['applications']['saas']

  # Filters
  DEFAULT_FILTERS = %w(active low_usage no_usage no_usage_data deactivated unlicensed all)

  USER_STATE = %w(Active Inactive)

  # ex: {"box"=>{"status"=>"df_string_01", "role"=>"df_string_02", "space_allocated"=>"df_number_01", "space_used"=>"df_number_02", "max_upload_size"=>"df_number_03"}, ...}
  DI_ADDITIONAL_COLUMN_DATATYPE_MAPPING = DI_SOFTWARE.each_with_object({}) do |(app_name, data), hash|
    hash[app_name] = data['additional_columns'].transform_values { |additional_column| additional_column['data_type'] }
  end

  # ex: {"box"=>{"status"=>{"data_type"=>"df_string_01", "column_name"=>"df_string_01", "choices"=>["Active", "Inactive"]}, "space_allocated"=>{"data_type"=>"df_number_01", "column_name"=>"df_bigint_01", "metric"=>{"source_unit"=>"gigabytes", "base_unit"=>"bytes", "type"=>"storage"}}}, ...}
  DI_ADDITIONAL_COLUMNS_BY_APP_NAME = DI_SOFTWARE.each_with_object({}) do |(app_name, data), hash|
    hash[app_name] = data['additional_columns']
  end

  # ex: [["box", ["status", "role", "space_allocated", "space_used", "max_upload_size"], "box"], ...]
  DI_USAGE_INFO = DI_SOFTWARE.map do |app_name, data|
    [app_name, data['additional_columns'].keys, data['source']]
  end.freeze

  # ex: ["groups", "license_type", "assigned_products", ...]
  DI_SORTING_EXCLUDED_COLUMNS = DI_ADDITIONAL_COLUMN_DATATYPE_MAPPING.flat_map do |_, app|
    app.select { |_, value| value.start_with?('df_string_array_') }.keys
  end.freeze

  # ex: ["box", "docusign", "dropbox for business", "g suite", ...]
  DI_USAGE_APPS = DI_USAGE_INFO.map(&:first).deep_freeze
  # ex: {"box"=>["status", "role", "space_allocated", "space_used", "max_upload_size"]}
  DI_USER_USAGE_COLUMNS_BY_APP_NAME = Hash[DI_USAGE_INFO.map { |e| [e[0], e[1]] }].deep_freeze
  # ex: {"box"=>"box", "docusign"=>"docusign", "dropbox for business"=>"dropbox", "g suite"=>"gsuite", ...}
  DI_USAGE_SOURCES_BY_APP_NAME = Hash[DI_USAGE_INFO.map { |e| [e[0], e[2]] }].deep_freeze

  SOFTWARE_IDP_SOURCES = %w(azuread onelogin okta gsuite).freeze

  # Filter keys
  FILTER_KEYS = [
    ['License Type', 'license_type']
  ]

  # def: [column_type, dom_type, operator_type]
  WORKFLOW_DATA_TYPE_MAPPING = [
    %w[df_string text text custom_text],
    %w[df_string_array text text_array custom_json_text_array],
    %w[df_integer number numeric custom_number],
    %w[df_bigint number numeric custom_number]
  ]

  # ex: {"df_string"=>"text", "df_string_array"=>"text", "df_integer"=>"number", "df_bigint"=>"number"}
  WORKFLOW_DOM_TYPE_MAPPING = Hash[WORKFLOW_DATA_TYPE_MAPPING.map { |e| [e[0], e[1]] } ]
  # ex: {"df_string"=>"text", "df_string_array"=>"text", "df_integer"=>"numeric", "df_bigint"=>"numeric"}
  WORKFLOW_OPERATOR_TYPE_MAPPING = Hash[WORKFLOW_DATA_TYPE_MAPPING.map { |e| [e[0], e[2]] } ]
  # ex: {"text"=>"custom_text", "numeric"=>"custom_number"}
  WORKFLOW_DOM_TYPE_VS_FIELD_TYPE = Hash[WORKFLOW_DATA_TYPE_MAPPING.map { |e| [e[1], e[3]] } ]

  FILTER_KEYS_BY_KEY_NAME = Hash[FILTER_KEYS.map { |e| [e[0], e[1].to_sym] } ]
  SOFTWARE_USAGE_DATE_FORMAT = '%Y-%m-%d  %H:%M:%S'.freeze

  USER_STALENESS_STATE = {
    1 => 'Inactive',
    0 => 'Active'
  }.freeze

  class << self
    def state_list
      Cmdb::ApplicationUser::USER_STATE.sort
    end

    def staleness_state_list
      Software::ApplicationUserConstants::USER_STALENESS_STATE.sort
    end

    def source_list
      Account.current.cmdb_application_user_sources.map { |source| [source.choice_id, source.name] }
    end

    def state_names_by_key
      Software::ApplicationUserConstants::USER_STALENESS_STATE.sort.to_h
    end

    def source_names_by_key
      Account.current.cmdb_application_user_sources.map.to_h { |source| [source.id, source.name] }
    end
  end
end
