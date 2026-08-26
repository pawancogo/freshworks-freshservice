module Itil::CustomReports::Constants::CmdbConstants
	include Cmdb::CmdbConstants

	FUTURE_DATE_FIELDS = []


	FILTER_OPTIONS_AJAX = [
		[:general_department,	    "/itil/custom_reports/cmdb/fetch_option_list",	:one_time_ajax			],
		[:general_location,  	    "/itil/custom_reports/cmdb/fetch_option_list",	:one_time_ajax			],
		[:default_product, 		    "/itil/custom_reports/cmdb/fetch_option_list",	:one_time_ajax			],
		[:default_vendor,		    "/itil/custom_reports/cmdb/fetch_option_list",	:one_time_ajax			],
		[:default_domain, 		    "/itil/custom_reports/cmdb/fetch_option_list",	:one_time_ajax			],
		[:default_installed_machine, "/cmdb/items/autocomplete",					:autocomplete_dropdown	],
		[:general_used_by,	 	     "/search/autocomplete/requesters",				:autocomplete_dropdown	] 
	]

	FILTER_AJAX_DOMTYPE_BY_FIELDTYPE = Hash[FILTER_OPTIONS_AJAX.map{|i| [i[0],i[2]]}]
	FILTER_AJAX_URL_BY_FIELDTYPE     = Hash[FILTER_OPTIONS_AJAX.map{|i| [i[0],i[1]]}]
    #TODO-Srini : Full usage of this needs to be checked with report team
	AUTHOR_TYPE = [ 
		[1,  'User',		:user],
		[2,  'Itil::Probe',	:probe],
		[3,  'Itil::ScanAgent',	:scan_agent],
		[4,  'Integration::GoogleAccount', :chrome_connector],
		[5,  'Integrations::JamfConnector', :jamf]
	]

	AUTHOR_TYPE_BY_KEY = Hash[AUTHOR_TYPE.map{|i| [i[0],i[2]]}]
	AUTHOR_TYPE_BY_ACTUALS = Hash[AUTHOR_TYPE.map{|i| [i[1],i[2]]}]

	FILTER_DOMTYPE = [:date,:number,:integer,:bigint,:checkbox,:dropdown,:dropdown_blank]

	FIELD_DOMTYPE = [:date,:number,:integer,:bigint,:checkbox,:dropdown,:dropdown_blank,:text]

	GROUP_BY_DOMTYPE = [:date,:checkbox,:dropdown]

	DATE_DOMTYPE = [:date]

	METRIC_DOMTYPE = [:number,:integer,:bigint]

	#CI Type Domtype Vs Domtype used for filter construction in UI Vs Operator Type
	CI_TYPE_MAPS = [
		[:date, 	  		 "date_range", 	   		"date_comparison"	],
		[:dropdown, 		 "custom_select",  		"multi_select"		],
		[:number,   		 "number",		   		"comparison"		],
		[:integer,  		 "number",		   		"comparison"		],
		[:bigint,	  		 "number",		   		"comparison"		],
		[:checkbox,		 	 "checkbox",	   		"checkbox"			],
		[:dropdown_blank,    "nested_multi_select", "multi_select"		]
	]

	CI_TYPE_DOM_BY_UI_DOMTYPE = Hash[CI_TYPE_MAPS.map { |i| [i[0], i[1]] }]
	CI_TYPE_DOM_BY_OPERATOR_TYPE = Hash[CI_TYPE_MAPS.map { |i| [i[0], i[2]] }]


	TABLE_NAME_BY_LEVEL = {
		:cmdb_ci_level_0_fields => 0,
		:cmdb_ci_level_1_fields => 1,
		:cmdb_ci_level_2_fields => 2,
		:cmdb_ci_level_3_fields => 3,
		:cmdb_ci_level_4_fields => 4
	}

  
    #This map includes General Properties as well as Redshift Fields
    #Same constant used during 1) Filter Pre-Transformation, 2) Filter and Field display, 3)Field Post data fetch 4) Chart metrics
    #MAP FORMAT : (filter_name VS MySQLField VS RedshiftField Vs FieldType Vs Domtype(as in yml))
    #Any change in filter name [0] or field type [3], to also be changed in default_filters and redshift_filters of CmdbReportProperties 
	GENERAL_PROP_MAP =[
		[:display_id, 					:display_id,					:display_id,					"general_display_id",  	nil 	 ],
		[:ci_type_id,  					:ci_type_id, 					:ci_type_id,					"general_ci_type",		:dropdown],
		[:impact,						:impact,						:impact,						"general_impact", 		:dropdown],
		[:user_id,						:user_id,						:user_id,						"general_used_by",		:dropdown],
		[:department_id, 				:department_id, 				:department_id,					"general_department",	:dropdown],
		[:location_id,					:location_id, 					:location_id,					"general_location",		:dropdown],
		[:agent_id, 					:agent_id, 						:agent_id,						"general_managed_by",   :dropdown],
		[:author_type, 					:author_type, 					:author_type,					"general_author_type",	:dropdown],
		[:asset_tag, 					:asset_tag, 					:asset_tag,						"default_asset_tag",	:text	 ]
	]

	REDSHIFT_PROP_MAP =[
		[:associated_incidents_count, 	:associated_incidents_count, 	:associated_incidents_count,	"rs_incidents_count",	:number	 ],
		[:associated_problems_count, 	:associated_problems_count,		:associated_problems_count,		"rs_problems_count",	:number  ],
		[:associated_changes_count, 	:associated_changes_count,		:associated_changes_count,		"rs_changes_count",		:number  ]
	]

	LEVEL_IN_CORE_MAP = [
		[:product_id,					:product_id,					:product_id,					"default_product",		:dropdown ],
		[:vendor_id,					:vendor_id,						:vendor_id,						"default_vendor",		:dropdown ],
		[:cost,							:cost,							:cost,							"general_cost",			:number   ],
		[:product_acq_mode,				:product_acq_mode,				:product_acq_mode,				"default_product_acq_mode",			:dropdown   ]
	]

	DEFAULT_DATES_MAP = [
		[:created_at,					:created_at,					:created_at,					"general_created_at",	:date]
	]

	PROPETIES_MAP = GENERAL_PROP_MAP + REDSHIFT_PROP_MAP + DEFAULT_DATES_MAP

	DEFAULT_FILTER_MAP = PROPETIES_MAP + LEVEL_IN_CORE_MAP

	FILTER_TO_ETL_MAPPTING = Hash[DEFAULT_FILTER_MAP.map{|i| [i[0],i[2]]}]
	FILTER_BY_LABEL = Hash[DEFAULT_FILTER_MAP.map{|i| [i[0],i[3]]}]
	DATE_FILTER_BY_LABEL = Hash[DEFAULT_DATES_MAP.map{|i| [i[0],i[3]]}]
    NATIVE_FIELDS_BY_ETL_FIELDS = Hash[DEFAULT_FILTER_MAP.map{|i| [i[2],i[1]]}]
    LEVEL_IN_CORE_LABEL = Hash[LEVEL_IN_CORE_MAP.map{|i| [i[0],i[3]]}]

    LEVEL_IN_CORE_REF_ID = [:cloud,:hardware,:software,:consumable,:business_service]
    
    LEVEL_IN_CORE_MAP_FIELD_TYPES = [:default_product,:default_vendor,:default_cost,:default_cloud_cost]

    #Field Name Vs MySQL Fields
    NATIVE_HITS = {
    	:name 		=> :name,
    	:display_id => :display_id,
    	:ci_type_id => :ci_type_id,
    	:impact 	=> :impact,
    	:user_id    => :user_id,
    	:department_id => :department_id,
    	:location_id => :location_id,
    	:author_type => :author_type,
    	:agent_id    => :agent_id,
    	:author_id   => :author_id,
    	:created_at  => :created_at,
    	:asset_tag   => :asset_tag
    }


    ASSOC_HITS = {
    	# :ci_type_id => :ci_type,
    	:user_id    => :user,
    	:department_id => :department,
    	:location_id => :location,
    	:contract_id => :contract_items
    }

    CACHE_HITS = [:agent_id,:author_id]


    POST_FETCH_TRANSFORMS = []

	#Post transform constants
    EAGER_LOAD_FIELDS = [:asset_id,:ci_type_id,:associated_problems_count,:associated_incidents_count,:associated_changes_count,:deleted,:product_id,:vendor_id,:cost,:product_acq_mode]
  

	#Field Type of Date Filters
	DATE_FILTERS = [:default_report_date,:default_acquisition_date,:default_warranty_expiry_date,:default_last_audit_date,:default_installation_date,:default_license_expiry_date,
					:default_last_audit_date,:default_free_space_checked_on,:default_cloud_last_audit_date,:general_created_at]

	DEFAULT_CI_DATE_FIELD_TYPE = [:default_acquisition_date,:default_warranty_expiry_date,:default_installation_date,:default_license_expiry_date]			

	FUTURE_DATE_FIELD_TYPE = [:default_warranty_expiry_date,:default_license_expiry_date]

   LEVEL_PICKERS = [
   	[:default_product,  		 :bigint_ci_01,		 0],
   	[:default_vendor,   		 :bigint_ci_02,		 0],
   	[:default_installed_machine, :bigint_ci_03,		 0],
   	[:default_domain,			 :bigint_ci_03,		 0],
   	[:default_asset_state,       :integer_ci_01,	 0],
   	[:default_aws_account,		 :bigint_ci_01,		 1],
   	[:default_aws_region, 		 :integer_ci_01,	 1]
   ]


   LEVEL_PICKERS_BY_COL_NAME = Hash[LEVEL_PICKERS.map { |i| [i[0], i[1]] }]

	LEVEL_0_FIELD_PICKERS = [:default_product,:default_vendor,:default_installed_machine,:default_domain,:default_asset_state]
	LEVEL_1_FIELD_PICKERS = [:default_aws_account,:default_aws_region]

	LEVEL_FIELD_PICKERS = LEVEL_0_FIELD_PICKERS + LEVEL_1_FIELD_PICKERS

	PICKABLE_ROOTS_REF_IDS = [:cloud,:hardware,:software,:consumable]

	PRE_SELECTED_FIELDS  = [:impact,:location_id,:user_id,:display_id]

	DEFAULT_CI_TIME_PERIOD = [[7, :any_time,  "custom_reports.date_ranges.any_time",	false  ]]

	DEFAULT_CHART_METRICS = {
		:group_by  => "ci_type_id",
		:time_line => "created_at",
		:aggr_on   => "asset_id",
		:aggr_func => "count"
	}


	DEFAULT_REPORT_HASH = {
		:filter_hash     => [{:name=>"created_at", :operator=>"time_period", :value=>"2", :fieldtype=>"default_report_date"},{:name=>"ci_type_id", :fieldtype=>"default_ci_type", :operator=>"is", :value=>"0"}],
		:attributes_list => {:group_by=>{}, :attr_list=>[{:name=>"name", :label=>"Asset Name", :field_type=>"general_name"}, {:name=>"display_id", :label=>"Config Item ID", :field_type=>"general_display_id"}, {:name=>"impact", :label=>"Impact", :field_type=>"general_impact"}, {:name=>"user_id", :label=>"Used By", :field_type=>"general_used_by"}, {:name=>"location_id", :label=>"Location", :field_type=>"general_location"}]}
	}
	
	#Name Vs Path Vs display label prefix Vs fetch key
	ANCHORED_FIELDS = [
		[:display_id, "/cmdb/items/", "CI-", :display_id],
		[:name,		  "/cmdb/items/", 	nil, :display_id]
	]

	#Root Ref ID Vs Level Vs Column Name Vs Field Type

	FUTURE_DATES = [
		[ :hardware, 0, :datetime_ci_01 ], #default_acquisition_date
		[ :hardware, 0, :datetime_ci_02 ], #default_warranty_expiry_date
		[ :software, 0, :datetime_ci_01 ], #default_installation_date
		[ :software, 0, :datetime_ci_02 ]  #default_license_expiry_date
	]	

  ROOT_CMDB_CATEGORIES_WITH_VERBS = [:hardware, :software]

end
