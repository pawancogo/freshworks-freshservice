#frozen_string_literal: true
module Cmdb::CmdbHelper
  include Cmdb::ApplicationClassification
	include LookupFields::HandlerMethods

	FIELDS_SHOWN = ["default_asset_tag", "default_serial_number", "default_asset_state", "default_warranty_expiry_date", "default_product","default_cost"]

	DISPLAY_ORDER_VS_COL_HASH = {"0" => "cmdb_config_items.created_at", "1" => "cmdb_config_items.name",
								 "2" => "cmdb_ci_types.label" , "3" => "cmdb_locations.name", "4" => "users.name",
								 "5" => "itil_departments.name"}
	ES_DISPLAY_ORDER_VS_COL_HASH = {"0" => "created_at", "1" => "name", "2" => "ci_type.label" ,
									"3" => "location.name", "4" => "user.name", "5" => "department.name"}
	TMP_ES_DISPLAY_ORDER_VS_COL_HASH = {"0" => "created_at", "1" => "name", "2" => "ci_type.label.raw" ,
									"3" => "location.name.raw", "4" => "user.name.raw", "5" => "department.name.raw"}
	ES_V2_DISPLAY_ORDER_VS_COL_HASH = {"0" => "created_at", "1" => "name", "2" => "ci_type_label" ,
									"3" => "location_name", "4" => "used_by", "5" => "department_name"}

	DISPLAY_SORTING_ORDER_OPTIONS = [ "asc", "desc" ]

  ASSET_SEARCH_API_ENTITIES = ['name', 'asset_tag', 'serial_number'].freeze
  ASSET_SEARCH_API_ADDITIONAL_ENTITIES = %w(uuid item_id mac_addresses ip_addresses imei_number).freeze

	DEFAULT_CREATE_CHANGE_KEYS = %w(id account_id created_at updated_at name display_id)

	ASSETS_PER_PAGE = 50

	PROBE_AUTHOR = 'Itil::Probe'
  SCCM_PROBE_AUTHOR = 'Itil::Probe::SCCM'
  USER_AUTHOR = 'User'
  SCAN_AGENT_AUTHOR = 'Itil::ScanAgent'
  CHROME_CONNECTOR_AUTHOR = 'Integrations::GoogleAccount'
  JAMF_AUTHOR = 'Integrations::JamfConnector'
  TANIUM_AUTHOR = 'Integrations::Tanium'
  AZURE_DISCOVERY_AUTHOR = 'Cmdb::AzureDiscovery'
  AWS_DISCOVERY_AUTHOR = 'Cmdb::AwsDiscovery'
  VMWARE_VCENTER_DISCOVERY_AUTHOR = 'Cmdb::VMwareVCenterDiscovery'
  DEVICE_42_AUTHOR = 'Device 42'.freeze
  GCP_DISCOVERY_AUTHOR = 'Cmdb::GcpDiscovery'
  AIRWATCH_AUTHOR = 'Airwatch'.freeze
  INTUNE_AUTHOR = 'Intune'.freeze
  AUTOMOX_AUTHOR = 'Automox'.freeze
  WORKFLOW_AUTHOR = 'Workflow'.freeze
  SECPOD_AUTHOR = 'SecPod'.freeze

  NATIVE_DISCOVERY_SUPPORTED_CLOUD_PROVIDERS = %w[AWS AZURE VMWARE_VCENTER]
  DISCOVERY_SCANNED_CLOUD_PROVIDER_TO_PROVIDER_DROPDOWN_CHOICE = { # add entry here if provider value sent by agent/probe is different from the provider dropdown choice.
    'VMWARE_VCENTER' => 'VMWARE VCENTER'
  }.freeze

  AUTHORS = [
    [PROBE_AUTHOR, 'probe', 'Discovery Probe', 1],
    [SCCM_PROBE_AUTHOR, 'sccm_probe', 'SCCM Probe', 2],
    [USER_AUTHOR, 'user', 'User', 3],
    [SCAN_AGENT_AUTHOR, 'scan_agent', 'Discovery Agent', 4],
    [CHROME_CONNECTOR_AUTHOR, 'chrome_connector', 'Chrome Connector', 5],
    [JAMF_AUTHOR, 'jamf', 'Jamf Connector', 6],
    [AZURE_DISCOVERY_AUTHOR, 'azure_discovery', 'Azure Discovery', 7],
    [AWS_DISCOVERY_AUTHOR, 'aws_discovery', 'AWS Discovery', 8],
    [VMWARE_VCENTER_DISCOVERY_AUTHOR, 'vmware_vcenter_discovery', 'VMware VCenter Discovery', 9],
    [DEVICE_42_AUTHOR, 'device_42', 'Device42', 10],
    [GCP_DISCOVERY_AUTHOR, 'gcp_discovery', 'GCP Discovery', 11],
    [AIRWATCH_AUTHOR, 'airwatch', 'Airwatch', 12],
    [INTUNE_AUTHOR, 'intune', 'Intune', 13],
    [AUTOMOX_AUTHOR, 'automox', 'Automox', 14],
    [WORKFLOW_AUTHOR, 'workflow', 'Workflow', 15],
    [SECPOD_AUTHOR, 'secpod', 'SecPod', 16],
    [TANIUM_AUTHOR, 'tanium', 'tanium', 17]
  ].deep_freeze

  DISCOVERY_AUTHORS = AUTHORS.each_with_object({}) { |i, r| r[i[0]] = i[1] unless i[0] == USER_AUTHOR || i[0].eql?(WORKFLOW_AUTHOR) }
  DISCOVERY_AUTHORS_LABEL = AUTHORS.each_with_object({}) { |i, r| r[i[0]] = i[2] unless i[0] == USER_AUTHOR || i[0].eql?(WORKFLOW_AUTHOR) }
	BASIC_DISCOVERY_AUTHORS_SOURCE_IDS = AUTHORS.each_with_object([]) { |i, arr| arr << i[3] unless [USER_AUTHOR, WORKFLOW_AUTHOR, DEVICE_42_AUTHOR].include?(i[0]) }
	MANAGED_ASSET_AUTHORS_LABEL = AUTHORS.each_with_object([]) { |i, arr| arr << i[2] if [PROBE_AUTHOR, SCAN_AGENT_AUTHOR, SCCM_PROBE_AUTHOR].include?(i[0]) }
	DEVICE42_AUTHOR_LABEL = AUTHORS.find { |i| i[0] == DEVICE_42_AUTHOR }.third # plucking d42 label from the author list
	ASSET_SOURCES_BY_NAME = Hash[AUTHORS.map { |author| [author[2], author[1]] }]
  MKP_APP_AUTHORS = AUTHORS.each_with_object({}) { |i, arr| arr[i[0]] = i[1] if [ DEVICE_42_AUTHOR, AIRWATCH_AUTHOR, INTUNE_AUTHOR, AUTOMOX_AUTHOR, SECPOD_AUTHOR,  TANIUM_AUTHOR].include?(i[0]) }
  MKP_APP_DISPLAY_NAMES = { DEVICE_42_AUTHOR => 'Device42 for Freshservice', INTUNE_AUTHOR => 'Intune', AUTOMOX_AUTHOR => 'Automox', AIRWATCH_AUTHOR => 'Airwatch vmware', SECPOD_AUTHOR => 'SecPod SanerNow' }.freeze
  AUTHORS_LABEL = Hash[AUTHORS.map { |i| [i[0], i[2]] }]
  NATIVE_DISCOVERY_SUPPORTED_CLOUD_TYPE_AUTHOR_LABELS = AUTHORS.map { |i| i[2] if [AWS_DISCOVERY_AUTHOR, AZURE_DISCOVERY_AUTHOR, VMWARE_VCENTER_DISCOVERY_AUTHOR].include?(i[0]) }.compact.freeze
  ASSET_AUTHORS_BY_NAME = Hash[AUTHORS.map { |author| [author[0], author[1]] }]
	SOURCE_ID_BY_AUTHOR_LABEL = Hash[AUTHORS.map { |i| [i[2], i[3]] }]
	SOURCE_ID_BY_AUTHOR_TYPE = Hash[AUTHORS.map { |i| [i[0], i[3]] }]
	USER_AUTHOR_SOURCE_ID = SOURCE_ID_BY_AUTHOR_TYPE[USER_AUTHOR]
	D42_AND_MANAGED_ASSET_AUTHORS_LABEL = AUTHORS.each_with_object([]) { |i, arr| arr << i[2] if [PROBE_AUTHOR, SCAN_AGENT_AUTHOR, SCCM_PROBE_AUTHOR, DEVICE_42_AUTHOR].include?(i[0]) }.freeze
	BUSINESS_IMPACT = [
		[ :low,   "low" ,          1 ],
		[ :medium, "medium",        2 ],
		[ :high,   "high" ,         3 ]
	]

	BUSINESS_IMPACT_OPTIONS = BUSINESS_IMPACT.map { |i| [i[1], i[2]] }
	BUSINESS_IMPACT_OPTIONS_HASH = BUSINESS_IMPACT.collect { |i| {label: i[1].to_s.capitalize, value: i[1].to_s} }
	BUSINESS_IMPACT_OPTIONS_BY_KEY = Hash[*BUSINESS_IMPACT.map { |i| [i[2], i[1]] }.flatten]
	BUSINESS_IMPACT_OPTIONS_BY_TOKEN = Hash[*BUSINESS_IMPACT.map { |i| [i[0], i[2]] }.flatten]
	BUSINESS_IMPACT_ID_VALUE = BUSINESS_IMPACT.map { |i| {id: i[2], value: i[1].to_s.capitalize } }
	BUSINESS_IMPACT_CHOICES = Hash[*BUSINESS_IMPACT.map { |i| [i[2], i[1].to_s.capitalize] }.flatten]

	USAGE_TYPE = [
		[:permanent, "permanent", 1],
		[:loaner, "loaner", 2]
	]
	USAGE_TYPE_OPTIONS = USAGE_TYPE.map { |i| [i[1], i[2]] }
	USAGE_TYPE_OPTIONS_HASH = USAGE_TYPE.collect { |i| {label: i[1].to_s, value: i[1].to_s} }
	USAGE_TYPE_OPTIONS_BY_KEY = Hash[USAGE_TYPE.map { |i| [i[2], i[1]] }]

    IN_USE = 1
    MISSING = 2
    IN_TRANSIT = 3
    IN_STOCK = 4
    RETIRED = 5

	DEFAULT_CI_ASSET_STATES = {"In Use" => "in_use", "Missing" => "missing", "In Transit" => "in_transit", "In Stock" => "in_stock", "Retired" => "retired", "Reserved" => "reserved"}

	WF_CONFIG = YAML.load_file(Rails.root.join('config/workflow_fields.yml')).freeze
	WF_EVENT_FIELDS = WF_CONFIG.map { |k, v| k if v.key?('event') }.compact.freeze
	WF_FILTER_FIELDS = WF_CONFIG.map { |k, v| k if v.key?('filter') }.compact.freeze
	WF_ACTION_FIELDS = WF_CONFIG.map { |k, v| k if v.key?('action') }.compact.freeze
	WF_PLACEHOLDER_FIELDS = WF_CONFIG.map { |k, v| k if v.key?('placeholder') }.compact.freeze

	#Used in APIv2 asset fields for showing choices. These fields are stored as integers in the DB. Hence they are associated with another modela and they dont have picklist values.
	DROPDOWN_IGNORED_FIELDS = ["default_product", "default_domain", "default_vendor", "default_aws_account", "default_depreciation_id"].freeze
	DROPDOWN_COL_TYPES =["dropdown_blank", "dropdown"]
	INTEGER_COL_TYPE_FIELDS_WITH_CHOICES = %w(default_aws_region default_asset_state default_health) # Fields with static choices but not of dropdown col type.

	DATE_FORMAT = [
		[1, '%Y-%m-%d %H:%M', "YYYY-MM-DD HH:mm", /\d{4}-\d{1,2}-\d{1,2}\s\d{1,2}:\d{1,2}$/],
		[2, '%m-%d-%Y %H:%M', "MM-DD-YYYY HH:mm", /\d{1,2}-\d{1,2}-\d{4}\s\d{1,2}:\d{1,2}$/],
		[3, '%d-%m-%Y %H:%M', "DD-MM-YYYY HH:mm", /\d{1,2}-\d{1,2}-\d{4}\s\d{1,2}:\d{1,2}$/]
	]

	DATE_FORMAT_FOR_EOL = [
		[1, '%Y-%m-%d', "YYYY-MM-DD", /\d{4}-\d{1,2}-\d{1,2}$/],
		[2, '%m-%d-%Y', "MM-DD-YYYY", /\d{1,2}-\d{1,2}-\d{4}$/],
		[3, '%d-%m-%Y', "DD-MM-YYYY", /\d{1,2}-\d{1,2}-\d{4}$/]
	] # Added for end of life import

	DATE_FORMAT_FOR_UI = Hash[*DATE_FORMAT.map { |i| [ i[2],i[0] ] }.flatten]
	DATE_FORMAT_FOR_RESQUE = Hash[*DATE_FORMAT.map { |i| [ i[0],i[1] ] }.flatten]
	DATE_FORMAT_FOR_EOL_REGEX = Hash[*DATE_FORMAT_FOR_EOL.map { |i| [ i[1], i[3] ] }.flatten] # get regular expression for date only format - '%Y-%m-%d' => /\d{4}-\d{1,2}-\d{1,2}$/
	DATE_TIME_REGEX = Hash[*DATE_FORMAT.map { |i| [ i[1], i[3] ] }.flatten] # get regular expression for date time format - '%Y-%m-%d %H:%M' => /\d{4}-\d{1,2}-\d{1,2}\s\d{1,2}:\d{1,2}$/
	DATE_FORMAT_FOR_ERROR_MSG = Hash[*DATE_FORMAT.map { |i| [ i[1], i[2] ] }.flatten] # get date format selected duirng asset import to show in error message
	DATE_ONLY_FORMAT_FOR_ERROR_MSG = Hash[*DATE_FORMAT_FOR_EOL.map { |i| [ i[1], i[2] ] }.flatten] # get date only field format for selected duirng asset import to show in error message

	DEPRECIATION_TYPE = [
		[ :declining_balance,	"declining_balance",		1],
		[ :straight_line,		"straight_line",			2],
		[ :sum_of_years_digit,	"sum_of_years_digit",		3]
	]

	DEPRECIATION_TYPE_OPTIONS_BY_TOKEN = Hash[*DEPRECIATION_TYPE.map { |i| [i[0], i[2]] }.flatten]
	DEPRECIATION_TYPE_OPTIONS_BY_VALUE = Hash[*DEPRECIATION_TYPE.map { |i| [i[2], i[1]] }.flatten]

	COMMON_LEVEL_FIELDS = [:"cmdb_ci_level_0_fields.bigint_ci_01", :"cmdb_ci_level_0_fields.bigint_ci_02", :"cmdb_ci_level_0_fields.decimal_ci_01"]

  DEFAULT_COLUMNS_ORDER = [:user_id, :department_id, :location_id, :agent_id, :group_id, :created_at, :updated_at, :impact, :end_of_life, :is_discovery_enabled, :author_type, :last_updated_source, :author_id, :last_updated_source_id, :sources].freeze

	SPECIAL_FIELDS_FOR_HARDWARE = [:usage_type]

	DEFAULT_COLUMNS = [
		[	:roots_ref_id,							'roots_ref_id',										:dropdown	],
		[	:"cmdb_ci_level_0_fields.bigint_ci_01", 'ci_type_fields.default_product',					:dropdown 	],
		[	:"cmdb_ci_level_0_fields.bigint_ci_02", 'ci_type_fields.default_vendor',					:dropdown 	],
		[	:"cmdb_ci_level_0_fields.decimal_ci_01", 'ci_type_fields.default_cost', 						:numeric 	],
		[	:deleted, 								'deleted', 											:boolean	],
		[	:disabled, 								'disabled', 										:boolean	],
		[	:"cmdb_ci_level_0_fields.datetime_ci_02", 'ci_type_fields.default_warranty_expiry_date', 	:time 		],
		[	:"cmdb_ci_level_0_fields.integer_ci_01", 'ci_type_fields.default_asset_state', 				:dropdown 	],
		[	:usage_type, 							 "cmdb.items.new.usage_type",						:dropdown	]
	]

	DEFAULT_COLUMNS_NAME_BY_TOKEN = Hash[*DEFAULT_COLUMNS.map {|i| [i[0], i[1]] }.flatten]
	DEFAULT_COLUMNS_CONTAINER_BY_TOKEN = Hash[*DEFAULT_COLUMNS.map { |i| [i[0], i[2]] }.flatten]

	FIELD_DOM_TYPE_TO_FILTER_CONTAINER = {
		:bigint => :numeric,
		:number => :numeric,
		:integer => :numeric,
		:date => :time,
		:text => :text,
		:dropdown => :dropdown,
		:dropdown_blank => :dropdown
	}

	DEFAULT_VIEWS = [
		[	:all_assets,	'cmdb.items.filters.default.all'	],
		[	:assets_added_in_last_30_days,	'cmdb.items.filters.default.last_30_days'	],
		[	:assets_with_warranty_expiring_in_next_30_days, 'cmdb.items.filters.default.expiring_in_30_days', Cmdb::CmdbConstants::CI_TYPES[:hardware]	],
		[	:assets_in_use,	'cmdb.items.filters.default.in_use', Cmdb::CmdbConstants::CI_TYPES[:hardware]	],
		[   :trash, 'cmdb.items.trash' ]
	]

	DEFAULT_VIEWS_NEW = DEFAULT_VIEWS.deep_dup << [:cloud_discovery, 'cmdb.items.filters.default.cloud_discovery', Cmdb::CmdbConstants::CI_TYPES[:computer]]

	CREATED_WITHIN_VALUES = [
	    [ :any_time,         'any_time',        "any_time"],
	    [ :today,            'today',             "today" ],
	    [ :yesterday,        'yesterday',     "yesterday" ],
	    [ :this_week,        'seven_days',         "week" ],
	    [ :this_month,       'thirty_days',       "month" ],
	    [ :two_months,       'two_months',   "two_months" ],
	    [ :six_months,       'six_months',   "six_months" ],
	    [ :set_date,         'set_date',       "set_date" ]
	  ]

  EXPIRY_RANGE_VALUES = [
		  [:any_time,          'any_time',          ''      ],
		  [ :today,            'today',             'today' ],
		  [ :yesterday,        'yesterday',     'yesterday' ],
		  [ :this_week,        'seven_days',         'week' ],
		  [ :this_month,       'thirty_days',       'month' ],
		  [ :next_30_days,       'custom_reports.date_ranges.next_30_days',  'next_30_days'],
		  [ :next_60_days,       'custom_reports.date_ranges.next_60_days',  'next_60_days'],
		  [ :next_90_days, 'custom_reports.date_ranges.next_90_days',  'next_90_days'],
		  [ :next_180_days,   'custom_reports.date_ranges.next_180_days', 'next_180_days'],
		  [ :set_date,         'set_date',       'set_date' ]
	]

	NONE_OPTION = ["cmdb.items.filters.none_option", "-1"].deep_freeze

    INVALID_MAC_ADDRESS = '000000000000'

    HEALTH = [
		[:needs_attention, "needs_attention", 1],
		[:operational, "operational", 2]
	]

	HEALTH_TYPE_OPTIONS = Hash[*HEALTH.map { |i| [i[0].to_sym, i[2]] }.flatten]
	HEALTH_TYPE_OPTIONS_BY_KEY = Hash[HEALTH.map { |i| [i[2], i[1]] }]
	HEALTH_TYPE_OPTIONS_BY_VALUE = Hash[HEALTH.map { |i| [i[0], i[1]] }]

	WF_ACTION_RESTRICTED_FIELDS = [:default_health]

    MAX_IDS_TO_EXCLUDE = 100 # max asset ids we can hide during association
	SOURCE_ID_MAPPINGS = {
		"#{AWS_DISCOVERY_AUTHOR}": 8,
		"#{AZURE_DISCOVERY_AUTHOR}": 7,
		"#{VMWARE_VCENTER_DISCOVERY_AUTHOR}": 9,
		"#{GCP_DISCOVERY_AUTHOR}": 11
	}.deep_freeze
	SOURCE_ID_MAPPING_KEYS = SOURCE_ID_MAPPINGS.keys.map(&:to_s).freeze

	VIRTUAL_SUBTYPES = { 'AWS' => 'Amazon EC2 Instance', 'AZURE' => 'Azure Virtual Machine', 'VMWARE_VCENTER' => 'VMWare' }.freeze

	def health_options
		HEALTH.map { |i| [i[2], I18n.t("ci_type_fields.health.#{i[1]}")] }
	end

	def es_index_vs_colname col_number
		ES_V2_DISPLAY_ORDER_VS_COL_HASH[col_number] || ES_V2_DISPLAY_ORDER_VS_COL_HASH["0"]
	end

   	def update_ci_es_indices model, conditions = nil
      	model.config_items.where(conditions).find_in_batches do |batch|
        	batch.each do |ci|
              ci.send_to_esv2_and_central
         	end
      	end
   	end

   	def get_field_details(ci_type, expiry_field_name = nil)
	  ci_type_fields =ci_type.ci_type_fields
	  field_types = {
			expiry_date_details: expiry_field_name.nil? ?
														 ((ci_type.root.ref_id == Cmdb::CmdbConstants::CI_TYPES[:software]) ? "default_license_expiry_date".freeze
																: "default_warranty_expiry_date".freeze)
														 : "default_#{expiry_field_name}",
			product_details: "default_product".freeze,
			vendor_details: "default_vendor".freeze,
			serial_number_details: "default_serial_number".freeze,
			asset_state_details: "default_asset_state".freeze,
			version_details: "default_version".freeze,
			license_type_details: "default_license_type".freeze,
			installed_machine_details: "default_installed_machine".freeze }
	  fields_array = ci_type_fields.where("field_type in (?)",field_types.values)
	  field_objects_hash = fields_array.inject({}) do |result, field|
		result[field_types.key(field.field_type)] = field
		result
	  end
	  field_objects_hash
	end

  	def get_audit_date(audit_info)
  	  Time.zone.at((audit_info["last_successful_audit_time"].to_i) / 1000).beginning_of_minute if audit_info && audit_info["last_successful_audit_time"].to_i != 0
  	end

  	def form_alias_name prefix, suffix
		suffix.blank? ? prefix : "#{prefix}_#{suffix}"
	end

	def check_for_one config_items
		(config_items.count == 1 ? config_items.first : nil) unless config_items.blank?
	end

  def citype_eval_scoper
    eval "Cmdb::CiType"
  end

	def load_ci_type_from_params
		begin
			@ci_type = Cmdb::CiType.find_from_cache({ id: params[:ci_type_id] }) unless params[:ci_type_id].nil?
		rescue ActiveRecord::RecordNotFound
			flash[:error] = I18n.t(ci_type_to_asset_type("cmdb.ci_type.disabled_msg"))
			render :json => { :success => false, :error => flash[:error] }.to_json and return
		end
	end

	def get_ci_export_fields(ci_type)
		fields = ci_type.path_field_objs
    fields.collect do |ff|
			{ label: ff.label, value: ff.name, type: ff.field_type, selected: false, levels: (ff.nested_levels || []) }
		end
	end

	def add_book_value_and_usage_type(fields, ci_type, account)
		if ci_type.root_id == account.ci_types.hardware.id
			fields << {:label => I18n.t("export_data.fields.ci.usage_type"), :value => "ci_usage_type".freeze, :selected => false}
			fields << {:label => I18n.t("cmdb.items.book_value")+"(#{account.currency_symbol})", :value => "calculate_depreciation".freeze, :selected => false}
		end
		fields
	end

	def calculate_book_value(depreciation, cost, salvage, acq_date)
		return nil if ( depreciation.nil? || cost.blank? || salvage.blank? || acq_date.blank?)
		"%0.02f" % Cmdb::DepreciationCalculator.send("get_#{DEPRECIATION_TYPE_OPTIONS_BY_VALUE[depreciation.depreciation_type]}_depreciation",
			cost.to_d, salvage, acq_date.to_date, depreciation.months).to_f
  	end

  	# Filter utilities - START

  	def show_filter_options(ci_type = nil)
  		@show_options ||= begin
	      populate_default_fields(ci_type) + populate_level_fields(ci_type)
	    end
  	end

  	def populate_default_fields(ci_type)
  		default_fields_hash = Asset::FieldsWrapper.new.asset_filter_fields
  		defs = []
  		column_order = DEFAULT_COLUMNS_ORDER
  		def_cols = column_order + (ci_type.present? ? ((ci_type.root.ref_id == Cmdb::CmdbConstants::CI_TYPES[:hardware]) ? SPECIAL_FIELDS_FOR_HARDWARE : [] ) : COMMON_LEVEL_FIELDS)
	    def_cols.each do |token|
	    	defs << default_fields_hash[token] and next if default_fields_hash[token]
	    	name = ((token == :department_id) ? msp_content_change(DEFAULT_COLUMNS_NAME_BY_TOKEN[token]) : I18n.t(DEFAULT_COLUMNS_NAME_BY_TOKEN[token], default: DEFAULT_COLUMNS_NAME_BY_TOKEN[token]) )  # default used in I18n translation, because some of the label is not translation key.
	        container = DEFAULT_COLUMNS_CONTAINER_BY_TOKEN[token]
	        defs << { get_op_list(container).to_sym => container,
	                        :condition => token,
	                        :name => name,
	                        :container => container,
	                        :operator => get_op_list(container),
	                        :options => get_default_choices({ :criteria_key => token}),
	                        :value => "",
	                        :f_type => :default,
	                        :ff_name => "default"  }
	    end
	    defs
  	end

  	def populate_level_fields(ci_type)
  		return [] if ci_type.nil?
  		defs = []
  		cf_list = get_all_level_fields(ci_type)
  		cf_list.each do |ci_type_id, fields|
  			fields.each do |f|
  				token = (f.table_name+"."+f.column_name).to_sym
  				next if f.dom_type.to_sym == :text
  				container = FIELD_DOM_TYPE_TO_FILTER_CONTAINER[f.dom_type.to_sym]
	  			defs << {   get_op_list(container).to_sym => container,
								 :condition => token,
								 :name => RailsFullSanitizer.sanitize(f.label),
								 :container => container,
								 :operator => get_op_list(container),
								 :options => get_default_choices({ :ci_type => ci_type, :field => f }),
								 :value => "",
								 :f_type => f.field_type,
								 :ff_name => f.name
				}.merge( get_if_nested_fields(f) )
  			end
  		end
  		defs
  	end

  	def get_all_level_fields(ci_type)
  		excluded_level_fields = ["text", "paragraph", "checkbox"]
  		self_and_parent_ids = ci_type.path_ids
  		cf_list = Account.current.ci_type_fields.where(["ci_type_id in (?) and deleted = false and col_type not in (?)", self_and_parent_ids, excluded_level_fields]).includes([:nested_fields,:picklist_values]).order("position").group_by(&:ci_type_id)
  	end

  	def get_if_nested_fields(field)
  		return {} unless field.field_type == "nested_field"
  		nested_fields_array = []

        field.nested_fields.each do |nf|
        	token = "#{nf.table_name}.#{nf.column_name}".to_sym
			nested_fields_array.push({get_op_list(:dropdown).to_sym => :dropdown,
				:condition => token,
				:name => RailsFullSanitizer.sanitize(nf.label),
				:container => :dropdown,
				:operator => get_op_list(:dropdown),
				:options => [],
				:value => "" ,
				:f_type => field.field_type,
				:ff_name => nf.name
			})
        end

        return { :nested_fields => nested_fields_array, :field_id => field.id }
  	end

  	def get_op_list(name)
	  	containers = Wf::Config.data_types[:asset_filters][name]
	  	container_klass = Wf::Config.containers[containers.first].constantize
	  	container_klass.operators.first
  	end

  	def get_all_operators_for(container)
  		containers = Wf::Config.data_types[:asset_filters][container]
  		container_klass = Wf::Config.containers[containers.first].constantize
	  	container_klass.operators
  	end

  	def get_itil_products(ci_type=nil)
  		if ci_type
  			ci_type.get_product_list
  		else
  			current_account.itil_products.select("itil_products.name,itil_products.id").where(["itil_products.status != ?",
  				Itil::Product::STATUS_KEYS_BY_TOKEN[:retired]]).all
  		end
  	end

  	def get_default_choices(args={})
  		if args[:criteria_key]
		    return impacts = BUSINESS_IMPACT_OPTIONS.map{|k,v| [v, I18n.t(k)]} if args[:criteria_key] == :impact
		    return departments = current_account.departments.map{|d| [d.id, d.name]} if args[:criteria_key] == :department_id
		    return locations = current_account.cmdb_locations.map{|l| [l.id, l.name]} if args[:criteria_key] == :location_id
		    return agents = current_account.all_agents_from_cache.collect { |p| [p.user.id, p.user.deactivated_name] } if args[:criteria_key] == :agent_id
		    return products = get_itil_products().map{|p| [p.id, p.name]} if args[:criteria_key] == :"#{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.product_field.to_s}"
		    return vendors = current_account.itil_vendors.map{|v| [v.id, v.name]} if args[:criteria_key] == :"#{Cmdb::CiLevel_0Field.table_name}.#{Cmdb::CiLevel_0Field.vendor_field.to_s}"
		    return date_opts = CREATED_WITHIN_VALUES.map{|opt| [opt[2], I18n.t(opt[1])]} if [:created_at, :updated_at].include?(args[:criteria_key]) || (args[:field] && args[:field].dom_type.to_sym == :date)
			return EXPIRY_RANGE_VALUES.map { |opt| [opt[2], I18n.t(opt[1])] } if args[:criteria_key] == :end_of_life || (args[:field] && args[:field].dom_type.to_sym == :date_only)
				# rubocop:disable Lint/UselessAssignment,Layout/CommentIndentation
            return author_type_options if args[:criteria_key] == :author_type
						return [[ true, I18n.t('enabled')], [ false, I18n.t('disabled')]] if args[:criteria_key] == :is_discovery_enabled
				# rubocop:enable Lint/UselessAssignment,Layout/CommentIndentation
  			return usage_types = USAGE_TYPE.map{|t| [t[2], I18n.t(t[0])]} if args[:criteria_key] == :usage_type
  			return groups = current_account.groups_from_cache.map {|g| [g.id, g.name]} if args[:criteria_key] == :group_id
  		elsif args[:field]
  			return HEALTH_TYPE_OPTIONS_BY_KEY.map { |k, v| [k, I18n.t("ci_type_fields.health.#{v}")] } if args[:field].health_field?
  			return products = get_itil_products(args[:ci_type]).map{|p| [p.id, p.name]} if args[:field].field_type.to_sym == :default_product
		    return vendors = current_account.itil_vendors.map{|v| [v.id, v.name]} if args[:field].field_type.to_sym == :default_vendor
			return date_opts = CREATED_WITHIN_VALUES.map{|opt| [opt[2], I18n.t(opt[1])]} if args[:field].dom_type.to_sym == :date
			return EXPIRY_RANGE_VALUES.map { |opt| [opt[2], I18n.t(opt[1])] } if args[:field] && args[:field].dom_type.to_sym == :date_only
			return states = Cmdb::CiTypeFieldValues.fetch_ci_asset_states(current_account).map(&:reverse) if args[:field].field_type.to_sym == :default_asset_state
			return domains = current_account.domains.map{|d| [d.id, d.name]} if args[:field].field_type.to_sym == :default_domain
			return aws_accounts = current_account.aws_accounts.map{|a| [a.id, a.name]} if args[:field].field_type.to_sym == :default_aws_account
			return aws_regions = Itil::AwsConstants::REGION_NAMES_BY_ID.to_a if args[:field].field_type.to_sym == :default_aws_region
			return args[:field].choices if args[:field].dom_type.to_sym == :dropdown # for all the dropdown picklist_value options
			return args[:field].nested_choices if args[:field].dom_type.to_sym == :dropdown_blank # for all the nested_field picklist_value options
  		end
  		return []
  	end

	def get_date_options(field_type)
	  return CREATED_WITHIN_VALUES.map { |opt| [opt[2], I18n.t(opt[1])] } if field_type.to_sym === :date
	  return EXPIRY_RANGE_VALUES.map { |opt| [opt[2], I18n.t(opt[1])] } if field_type.to_sym === :date_only
	end

    def author_type_options
      author_types = [[Cmdb::CmdbHelper::TANIUM_AUTHOR, I18n.t("cmdb.items.filters.tanium_label")], [Cmdb::CmdbHelper::PROBE_AUTHOR, I18n.t("cmdb.items.filters.probe_label")], [Cmdb::CmdbHelper::USER_AUTHOR, I18n.t("cmdb.items.filters.user_label")], [Cmdb::CmdbHelper::SCAN_AGENT_AUTHOR, I18n.t("cmdb.items.filters.scan_agent_label")], [Cmdb::CmdbHelper::CHROME_CONNECTOR_AUTHOR, I18n.t("cmdb.items.filters.chrome_connector_label")], [Cmdb::CmdbHelper::JAMF_AUTHOR, I18n.t("cmdb.items.filters.jamf_label")], [Cmdb::CmdbHelper::AZURE_DISCOVERY_AUTHOR, I18n.t("cmdb.items.filters.azure_discovery_label")], [Cmdb::CmdbHelper::AWS_DISCOVERY_AUTHOR, I18n.t("cmdb.items.filters.aws_discovery_label")], [Cmdb::CmdbHelper::VMWARE_VCENTER_DISCOVERY_AUTHOR, I18n.t("cmdb.items.filters.vmware_vcenter_discovery_label")], [Cmdb::CmdbHelper::DEVICE_42_AUTHOR, I18n.t("cmdb.items.filters.device_42_label")]]
      author_types.concat([[Cmdb::CmdbHelper::AUTOMOX_AUTHOR, I18n.t("cmdb.items.filters.automox_label")], [Cmdb::CmdbHelper::INTUNE_AUTHOR, I18n.t("cmdb.items.filters.intune_label")], [Cmdb::CmdbHelper::AIRWATCH_AUTHOR, I18n.t("cmdb.items.filters.airwatch_label")]])
      author_types.concat([[Cmdb::CmdbHelper::GCP_DISCOVERY_AUTHOR, I18n.t("cmdb.items.filters.gcp_discovery_label")]])
      author_types.sort_by(&:last)
    end

  	def get_none_option(tag:nil)
  		return @none_option ||= [I18n.t(NONE_OPTION[0]), NONE_OPTION[1]] unless tag
  		return "<option value='#{NONE_OPTION[1]}'>#{I18n.t(NONE_OPTION[0])}</option>".html_safe
  	end

	def can_manage? view
		privilege?(:manage_configuration_settings) or view[:user_id] == current_user.id
	end

	def fetch_users user_ids
		selected_users = current_account.all_users.where("id in (?)",user_ids).to_a unless user_ids.blank?
		return selected_users || []
	end

	def fetch_products(prod_ids)
		if prod_ids.blank?
			[]
		else
		  where_condition = ActiveRecord::Base.send(:sanitize_sql_array, ['id in (?)', prod_ids])
		  current_account.itil_products.where(where_condition).to_a
		end
	end

	def fetch_vendors(vendor_ids)
		if vendor_ids.blank?
			[]
		else
		  where_condition = ActiveRecord::Base.send(:sanitize_sql_array, ['id in (?)', vendor_ids])
		  current_account.itil_vendors.where(where_condition).to_a
		end
	end

	def fetch_installed_machines asset_ids
		selected_machines = current_account.config_items.where("id in (?)",asset_ids).to_a unless asset_ids.blank?
		return selected_machines || []
	end

	def scoper_user_filters
		current_account.asset_filters.my_filters
	end

	def get_custom_views_list
		scoper_user_filters.map { |f| {:id => f[:id], :name => f[:name], :ci_type_id => f.data[:ci_type_id].to_s, :default => false, :visibility => f.accessible.visibility, :user_id => f.accessible.user_id} }
	end

	def get_ci_type_from_cache ref_id
		return if ref_id.blank?
		Cmdb::CiType.find_from_cache({ref_id: ref_id}, true) # will search only within Cloud and Hardware subtree types.
	end

  def group_agents(asset)
    if asset&.group_id
      agent_list = current_account.users.where(agent_groups: { group_id: asset.group_id })
        .joins("inner join agent_groups on agent_groups.observer = false and users.account_id = agent_groups.account_id and users.id = agent_groups.user_id")
        .select("coalesce(concat(users.name,' ',users.string_uc02), users.name) as name, users.id").collect { |c| [c.name_with_suffix, c.id] }
      if !asset.agent_id || agent_list.any? { |a| a[1] == asset.agent_id }
        return agent_list
      end
      agt = current_account.technicians.find_by(id: asset.agent_id)
      if agt
      	agent_list << [ agt.name_with_suffix, asset.agent_id ]
      elsif asset.agent&.deactivated_agent?
      	agent_list << [asset.agent.deactivated_name, asset.agent_id]
      end
      return agent_list
    end
		if Account.current.multi_workspace_mode?
			agent_scoper = asset&.workspace
		else
			agent_scoper = current_account
		end
		agent_scoper = agent_scoper&.agents_from_cache || []
    agent_list = agent_scoper.collect { |c| [c.user.name_with_suffix, c.user.id] }
    agent_list << [asset.agent.deactivated_name, asset.agent_id] if asset&.agent&.deactivated_agent?
    agent_list
  end

  	# Filter utilities - END

  # Discovery uitilities - START
  def format_installation_date(inst_date, date_format)
    begin DateTime.strptime(inst_date, date_format) rescue nil end
  end

  def truncate_text(value)
    value.truncate(Cmdb::Discovery::Constants::TEXT_FIELD_MAX_LENGTH, omission: '')
  end

  def allow_software_discovery?(account, non_linux_machine)
    non_linux_machine || account.features_included?(:discover_linux_sw)
  end

  def non_linux_machine?(os_name, agent_os_type)
  	return agent_os_type != Itil::ScanAgent::OS_TYPES[:linux] if agent_os_type.present?
    Cmdb::Discovery::Constants::SW_DISCOVERY_UNSUPPORTED_LINUX_OS.find { |os| os_name.downcase.include?(os) }.blank?
  end
 # Discovery utilities - END

	def required_default_fields_name
		Cmdb::CmdbConstants::DEFAULT_MANDATORY_FIELDS | Cmdb::CiTypeField.required_default_fields.pluck(:name)
	end

	def required_import_field_name
		fields = required_default_fields_name
		fields << 'workspace' if Account.current.multi_workspace_mode?
		fields
	end

  def overwrite_asset_name?(account_id, asset, device_name_to_overwrite)
    is_update_name = asset.name.eql?(asset.alias_name&.sub("_#{account_id}", ''))
    is_update_name && (valid_display_name?(device_name_to_overwrite) || !valid_display_name?(asset.name))
  end

  def valid_display_name?(asset_name)
    asset_name.present? && !IPAddress.valid?(asset_name)
  end

  	def valid_mac_address_format?(mac_address)
      # checks for colon, hyphen and space separated 12 digit mac address
      mac_address.delete(' ').match?(/^(?:[0-9a-fA-F]{2}:){5}[0-9a-fA-F]{2}|(?:[0-9a-fA-F]{4}:){2}[0-9a-fA-F]{4}|(?:[0-9a-fA-F]{3}:){3}[0-9a-fA-F]{3}|(?:[0-9a-fA-F]{2}-){5}[0-9a-fA-F]{2}|(?:[0-9a-fA-F]{4}-){2}[0-9a-fA-F]{4}|(?:[0-9a-fA-F]{3}-){3}[0-9a-fA-F]{3}|(?:[0-9a-fA-F]{2}.){5}[0-9a-fA-F]{2}|(?:[0-9a-fA-F]{4}.){2}[0-9a-fA-F]{4}|(?:[0-9a-fA-F]{3}.){3}[0-9a-fA-F]{3}|(?:[0-9a-fA-F]{2}){5}[0-9a-fA-F]{2}$/)
    end

    def valid_mac_address?(str)
      str.present? && !str.gsub(/[^0-9A-Za-z]/, '').eql?(INVALID_MAC_ADDRESS) && valid_mac_address_format?(str)
    end

  def entity_type_options
    [
      [I18n.t('header.tabs.cmdb_assets'), 'assets', { 'data-type': 'assets' }],
      [I18n.t('accounts.agents'), 'agents', { 'data-type': 'others' }],
      [msp_enabled? ? I18n.t('accounts.show.msp_detail.contacts') : I18n.t('accounts.show.msp_detail.requesters'), 'requesters', { 'data-type': 'others' }],
      [msp_enabled? ? I18n.t('accounts.show.msp_detail.companies') : I18n.t('accounts.show.msp_detail.departments'), 'departments', { 'data-type': 'others' }],
      [I18n.t('cmdb.applications.list.software'), 'application', { 'data-type': 'application' }]
    ]
  end

  def software_type_options
    options = [[I18n.t('cmdb.applications.list.all_software'), '', { 'data-type': 'software_type' }]]
    Cmdb::Application::STATUS_CODES.values.each { |value| options << [I18n.t("cmdb.applications.list.status_map.#{value}"), value, { 'data-type': 'software_type' }] }
    options
  end

	def self.default_columns
		fields = DEFAULT_COLUMNS.dup
		Asset::FieldsWrapper.new.asset_filter_fields.each do |_key, value|
			fields << [ value[:condition], value[:name], value[:container] ]
		end
		fields.append([:workspace_id, 'ci_type_fields.default_workspace', :dropdown])
		fields
	end

	def self.custom_parameterize(string)
        string.gsub(/\s+/, '_').downcase
    end

	def self.default_columns_container_by_token
		Hash[*default_columns.map { |i| [i[0], i[2]] }.flatten]
	end

  def self.warranty_display_value(warranty_value)
    (warranty_value.present? && warranty_value > 0) ? ((((warranty_value / 12) > 0) ? ActionController::Base.helpers.pluralize(warranty_value / 12, 'Year') : '') + ' ' + (((warranty_value % 12) > 0) ? ActionController::Base.helpers.pluralize(warranty_value % 12, 'Month') : '' )) : '0 Months'
  end

  def alter_field_names_in_filter_condition(filter_query_hash)
    filter_fields = filter_query_hash.map { |query| query[:condition] }
    field_name_and_table_column_hash = {}
    Cmdb::CiTypeField.where('ci_type_id != ? AND ci_type_id IS NOT NULL AND name in (?) ', 0, filter_fields).select(:name, :table_name, :column_name).each do |field|
      field_name_and_table_column_hash[field.name] = "#{field.table_name}.#{field.column_name}"# level_field_condition(field)
    end
    Cmdb::NestedField.where(name: filter_fields).select(:name, :table_name, :column_name).each do |nested_field|
      field_name_and_table_column_hash[nested_field.name] = "#{nested_field.table_name}.#{nested_field.column_name}"# level_field_condition(nested_field)
    end
    filter_query_hash.each do |query|
      field_name = query[:condition]
        query[:condition] = field_name_and_table_column_hash[field_name] if field_name_and_table_column_hash.key?(field_name)
    end
   end

  %w(sortable filterable).each do |method|
    define_singleton_method "custom_#{method}_fields" do |asset_type|
      self_and_parent_ids = asset_type.path_ids
      col_types_to_neglect = method.eql?('sortable') ? %w(paragraph) : %w(text paragraph checkbox)
      conditions = ['ci_type_id in (?) AND col_type not in (?)', self_and_parent_ids, col_types_to_neglect ]
      valid_fields = []
      Cmdb::CiTypeField.visible.where(conditions).select(:id, :name, :field_type).includes([:nested_fields]).each do |type_field|
        valid_fields << type_field.name
        valid_fields.concat(type_field.nested_fields.pluck(:name)) if type_field.field_type == 'nested_field'
      end
      valid_fields
    end
  end

	def self.asset_type_from_query_hash(query_hash)
		return nil if query_hash.blank?
		asset_type_condition = query_hash.detect { |query| query[:condition] == 'ci_type_id' }
		asset_type_condition.present? ? asset_type_condition[:value] : nil
	end

  def cloud_take_action_supported(config_item)
    return (
      Account.current.itam_deprecated_cloud_actions? && config_item.cloud? &&
      Cmdb::CmdbConstants::TAKE_ACTION_SUPPORTED_CI_TYPES.include?(config_item.ci_type.ref_id) && Cmdb::CmdbHelper::SOURCE_ID_MAPPING_KEYS.include?(config_item.author_type)
    )
	end

  def fetch_department_from_user(user, department_id = nil)
    user_depts = user.departments.ids
    if user_depts.size == 1
      department_id = user_depts.first
    elsif department_id.present? # check user department mapping available (case: user and department are available)
      unless user_depts.include?(department_id)
        Rails.logger.info("Department (department_id: #{department_id}) is not one of user's departments (user_id: #{user.id}, user_departments: #{user_depts}). So setting department to null.")
        department_id = nil
      end
    end
    department_id
  end

	def get_ci_type_field_by_name(field_name)
		Account.current.ci_type_fields_from_cache.detect { |f| f.name == field_name }
	end

	def get_lookup_field_values(field, field_values)
    return nil if field.blank? || field_values.blank? || field_values.all?(&:blank?)

    field_values = field_values.filter_map { |value| value.to_i if value.present? }

		data_source = field.bo_lookup? ? field.bo_id : field.data_source_name
		ds_hash = { data_source => { field.name => field_values } }
		data = field.bo_lookup? ? bo_values(ds_hash) : get_source_values(ds_hash)
		data.with_indifferent_access.dig(field.name) || []
	end

	# Fetch the Lookup Field values by field object, and returns a { id, value }
	def get_value_by_lookup_field(field, field_value)
		get_lookup_field_values(field, [field_value])&.first
	end

	# Fetch the Lookup Field values by name, and returns a { id, value }
	def get_value_by_lookup_field_name(field_name, field_value)
		field = get_ci_type_field_by_name(field_name)
		get_lookup_field_values(field, [field_value])&.first
	end

	# Fetch the Lookup Field values by name, and returns a [{ id, name }]
	# Used in Filter pane when multiple values are selected
	def get_names_by_lookup_field_name(field_name, field_values)
		field = get_ci_type_field_by_name(field_name)
		data = get_lookup_field_values(field, field_values)
		return nil if data.nil?
		data.map do |item|
			item.transform_keys { |key| (key == 'value') ? 'name' : key }
		end
	end
end
