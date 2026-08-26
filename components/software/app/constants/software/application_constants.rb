# frozen_string_literal: true
module Software::ApplicationConstants
    SAAS_APP_MGMT_FIELDS = %w(insights_enabled minimum_usage_threshold)
    DEFAULT_FIELDS = [:name, :description, :application_type, :category, :status, :sources, :source, :publisher_id, :managed_by_id, :notes, :workspace_id]
    CUSTOM_FIELDS = [custom_field:{}]
    ADDITIONAL_DATA = [:additional_data]
    ADDITIONAL_DATA_HASH = [additional_data:{}]
    USAGE_FIELDS = %w(overview graph_data last_sync_date).freeze
    OVERVIEW_FIELDS = %w(key value).freeze
    GRAPH_FIELDS = %w(name description type data metric).freeze
  	ALL_FIELDS = (DEFAULT_FIELDS + CUSTOM_FIELDS).freeze
  	DEFAULT_PRIVATE_FIELDS = ( DEFAULT_FIELDS + %w(publisher_name directory_ref_id) ).freeze
  	ALL_PRIVATE_FIELDS = (DEFAULT_PRIVATE_FIELDS + CUSTOM_FIELDS).freeze
  	ATTRIBUTES_TO_BE_STRIPPED = %w(name description notes).freeze
  	API_FIELD_MAPPING = { user_id: :managed_by_id, manufacturer_id: :publisher_id, manufacturer_name: :publisher_name, source_list: :sources }.freeze
	INDEX_FIELDS = %w(filter discovered_view search_term _).freeze
  DEVICE42_INDEX_FIELDS = %w(filter).freeze
	BULK_DELETE_FIELDS = %w(ids).freeze
    BULK_DELETE_BY_CONFIG_ID_FIELDS = %w(config_id).freeze
	BULK_UPDATE_FIELDS = %w(ids status_id category).freeze
  SYNC_STATUS_FIELDS = %w(ids).freeze
  DEVICE42_FIELDS = %W(device42_id).freeze
	MAX_BULK_UPDATE_ITEMS = 50
	MAX_BULK_ITEMS = 100
  MAX_SYNC_STATUS_ITEMS = 50
	DEFAULT_ORDER_BY = :name
	DEFAULT_ORDER_TYPE = :asc
    ORDER_BY = %w(name status_id category manufacturer application_type workspace_id contract_value users_count installations_count created_at).freeze
  	PAGINATED_ACTIONS = %i(index installations licenses).freeze

	#filter
	DEFAULT_FILTERS = %w( managed restricted ignored discovered disabled in_review).freeze
	MIN_SEARCH_TERM_LENGTH = 2

	#installations -  constants
	INSTALLATIONS_ORDER_BY = %w(version installed_date asset user department created_at).freeze

	#licenses - constants
  LICENSES_FIELDS = (ApiConstants::DEFAULT_INDEX_FIELDS + ["only_available"]).freeze
	# Order By
	LICENSES_DEFAULT_ORDER_BY = "created_at"
	ORDER_BY_MAPPING = { "expiry_date" => "end_date" }.freeze
	LICENSES_ORDER_BY = %w( name license_type created_at status license_count expiry_date).freeze

	# Order Type
	LICENSES_DEFAULT_ORDER_TYPE = "desc"

	DELEGATED_LICENSE_FIELDS = %w( status license_count end_date ).freeze

	COMPLIANCE = {:unlicensed => 0,:compliant => 1,:non_compliant => 2, :nearing_non_compliance => 3}
	EXCLUDED_DEFAULT_INDEX_FIELDS = %w( "order_by", "order_type" ).freeze
	APP_TYPE_IN_ORDER = [ 1, 3, 2 ]
	INTEGRATION_FIELDS = %w(label instance_identifier config_id config_name)
	INTEGRATION_EXCLUDED_FIELDS = %w(directory_ref_id publisher_id publisher_name managed_by_id workspace_id)

  USAGE_DAYS_COUNT = 60
  USAGE_PERCENTAGE = 100
  USAGE_MASK_CONSTANT = 1152921504606846975 # to mask 60..63 digits
  UPDATE_USAGE = %w(users installations)
  STATUS_REVERSE_MAPPING = (Cmdb::Application::STATUS_KEYS_BY_LABELS).merge({'NULL': 'NULL', discovered: ['NULL', Cmdb::Application::STATUS_KEYS_BY_LABELS[:discovered]]})
  DATE_FORMAT = "%m/%d/%Y"
  LAST_WEEK = -> { return "#{Time.zone.now.at_beginning_of_week.last_week.strftime(DATE_FORMAT)}-#{Time.zone.now.last_week.at_end_of_week.strftime(DATE_FORMAT)}" }
  LAST_MONTH = -> { return "#{Time.zone.now.last_month.at_beginning_of_month.strftime(DATE_FORMAT)}-#{Time.zone.now.last_month.at_end_of_month.strftime(DATE_FORMAT)}" }
  NEXT_MONTH = -> { return "#{Time.zone.now.next_month.at_beginning_of_month.strftime(DATE_FORMAT)}-#{Time.zone.now.next_month.at_end_of_month.strftime(DATE_FORMAT)}" }
  NEXT_30_DAYS = -> { return "#{(Time.zone.now).strftime(DATE_FORMAT)}-#{(Time.zone.now + 30.days).strftime(DATE_FORMAT)}" }
  NEXT_TWO_MONTHS = -> { return "#{Time.zone.now.strftime(DATE_FORMAT)}-#{Time.zone.now.months_since(2).at_end_of_month.strftime(DATE_FORMAT)}" }
  NEXT_SIX_MONTHS = -> { return "#{Time.zone.now.strftime(DATE_FORMAT)}-#{Time.zone.now.months_since(6).at_end_of_month.strftime(DATE_FORMAT)}" }
  DATE_LITERAL_MAPPING = {
    today: 'today',
    yesterday: 'yesterday',
    last_24_hours: 1440,
    last_7_days: 10080,
    last_30_days: 43200,
    week: 'week',
    month: 'month',
    last_week: LAST_WEEK,
    last_month: LAST_MONTH,
    two_months: 'two_months',
    six_months: 'six_months',
    next_month: NEXT_MONTH,
    next_30_days: NEXT_30_DAYS,
    next_two_months: NEXT_TWO_MONTHS,
    next_six_months: NEXT_SIX_MONTHS
  }

  FILTER_LITERALS_MAPPING = {
    status_id: STATUS_REVERSE_MAPPING,
    application_type: Cmdb::Application::APP_TYPES.invert,
    created_at: DATE_LITERAL_MAPPING,
    updated_at: DATE_LITERAL_MAPPING,
    cf_date: DATE_LITERAL_MAPPING,
  }
  MKP_DIRECT_INTEGRATION_APP_NAMES = {"Zoom": "Zoom - Orch", "Slack": "Slack - Orch", "box": "Box - Orch", "Docusign": "DocuSign - Orch", "Smartsheet": "Smartsheet - Orch", "Dropbox": "Dropbox - SaaS Management", "Microsoft 365": "Microsoft 365 - SaaS Management" } # corresponnding MKP App name to SAM App name
  APP_WITH_NESTED_GRAPH_FILEDS = %w(salesforce).freeze
  SCHEDULES_PER_DAY_TO_UPDATE_USAGE_DATA = 28 # runs for 7 hours every 15 mins
  SCHEDULE_INTERVAL_IN_MINS_TO_UPDATE_USAGE_DATA = 15
  POD_TO_SCHEDULE_START_HR_IN_UTC = {
    'poduseast1' => 4,
    'podeucentral1' => 22,
    'podapsoutheast2' => 14,
    'podapsouth1' => 19
  }

  class << self
    def status_list
      Cmdb::Application::STATUS_CODES.sort.map { |id, name| [id, I18n.t("cmdb.applications.list.status_map.#{name}")] }
    end

    def category_list
      Account.current.cmdb_application_categories.map { |category| [category.id, category.name] }
    end

    def source_list
      Account.current.cmdb_application_sources.map { |source| [source.choice_id, source.name] }
    end

    def type_list
      Cmdb::Application::APP_TYPES.sort.map { |id, name| [id, I18n.t("cmdb.items.software_types.#{name}")] }
    end

    def publisher_list
      Account.current.itil_vendors.where(vendor_type: 1).map { |vendor| [vendor.id, vendor.name] }
    end

    def status_names_by_key
      Cmdb::Application::STATUS_CODES.sort.to_h { |id, name| [id, I18n.t("cmdb.applications.list.status_map.#{name}")] }
    end

    def category_names_by_key
      Account.current.cmdb_application_categories.map.to_h { |category| [category.id, category.name] }
    end

    def source_names_by_key
      Account.current.cmdb_application_sources.map.to_h { |source| [source.id, source.name] }
    end

    def type_names_by_key
      Cmdb::Application::APP_TYPES.sort.to_h { |id, name| [id, I18n.t("cmdb.items.software_types.#{name}")] }
    end

    def publisher_names_by_key
      Account.current.itil_vendors.where(vendor_type: 1).map.to_h { |vendor| [vendor.id, vendor.name] }
    end
  end
end
