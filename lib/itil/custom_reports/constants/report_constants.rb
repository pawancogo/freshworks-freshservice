module Itil::CustomReports::Constants::ReportConstants

	REPORTS_OPERATOR_LIST = {
		:is                     => 'is',
		:is_not                 => 'is_not',
		:between                => 'between',
		:selected               => 'selected',
		:not_selected           => 'not_selected',
		:time_period            => 'custom_reports.operator.date_operator.time_period',
		:date_range             => 'custom_reports.operator.date_operator.date_range',
		:in                     => 'custom_reports.operator.multi_select.in',
		:not_in                 => 'custom_reports.operator.multi_select.not_in',
		:equal                  => 'custom_reports.operator.comparison.equal',
		:not_equal              => 'custom_reports.operator.comparison.not_equal',
		:greater_than           => 'custom_reports.operator.comparison.greater_than',
		:greater_than_or_eql    => 'custom_reports.operator.comparison.greater_than_or_eql',
		:less_than              => 'custom_reports.operator.comparison.less_than',
		:less_than_or_eql       => 'custom_reports.operator.comparison.less_than_or_eql',
		:greater_date           => 'custom_reports.operator.comparison.greater_date',
		:lesser_date            => 'custom_reports.operator.comparison.lesser_date',
		:on_date            	=> 'custom_reports.operator.timer_types.on_date',
		:timer_text   			=> 'custom_reports.operator.timer_types.timer_text'
	}

	REPORTS_OPERATOR_TYPES = {
		:only_is		  => ["is"],
		:single_select 	  => ["is","is_not"],
		:multi_select     => ["is","is_not","in","not_in"],
		:date_range 	  => ["time_period","date_range"],
		:comparison       => ["equal","not_equal","greater_than","greater_than_or_eql","less_than","less_than_or_eql"],
		:date_comparison  => ["time_period","date_range","greater_date","lesser_date"],
		:checkbox         => [ "selected", "not_selected" ],
		:nestedlist       => [ "is" ],
		:timer_calendar_combo => ["timer_text","on_date","date_range","greater_date","lesser_date"],
		:timer_types 	  => ["equal","greater_than_or_eql","less_than_or_eql"],
		:only_time_period => ["time_period"]
	}

	CF_OPERATOR_TYPES = {
 	  "custom_dropdown" => "multi_select",
      "custom_checkbox" => "checkbox",
      "custom_number"   => "comparison",
      "nested_field"    => "multi_select",
      "custom_decimal"  => "comparison"
 	}

 	#ID Vs Key Vs Ruby Function
 	TIMER_TYPES = [
 		[1, :min,   :minute],
 		[2, :hour,  :hour],
 		[3, :day,	:day] 
 	]

 	TIMER_TYPES_ID_BY_KEY = Hash[TIMER_TYPES.map{|i| [i[0],i[1]] }]
 	TIMER_TYPES_ID_BY_FORMULA = Hash[TIMER_TYPES.map{|i| [i[0],i[2]] }]

	REPORT_TYPE = {
		:default => 1,
		:custom  => 0
	}
	

	CHART_TYPE = [
		[:vertical_bar,		1,	"BarChart"],
		[:horizontal_bar,   2,	"BarChart"],
		[:line_chart, 		3,	"LineChart"],
		[:pie_chart,		4,	"PieChart"]
	]

	CHART_TYPE_SYM_BY_ID = Hash[CHART_TYPE.map{|i| [i[0],i[1]] }]
	CHART_TYPE_SYM_BY_CLASS = Hash[CHART_TYPE.map{|i| [i[0],i[2]] }]

	FIELD_TYPE = {
		:aggregate 	=> 1,
		:group_by 	=> 2 ,
		:metric 	=> 3,
		:time_line 	=> 4 
	}
	
	DEFAULT_TIME_PERIOD = [
		[1, :last_7_days,  "custom_reports.date_ranges.last_7_days",	false  ],
		[2,	:last_30_days, "custom_reports.date_ranges.last_30_days",	false  ],
		[3, :last_90_days, "custom_reports.date_ranges.last_90_days",	false  ],
		[4, :next_7_days,  "custom_reports.date_ranges.next_7_days",	true   ],
		[5, :next_30_days, "custom_reports.date_ranges.next_30_days",	true   ],
		[6, :next_90_days, "custom_reports.date_ranges.next_90_days",	true   ],

	]
	
	DEFAULT_CI_TIME_PERIOD = [[7, :any_time,  "custom_reports.date_ranges.any_time",	false  ]]

	DEFAULT_TIME_PERIOD_BY_KEY = Hash[(DEFAULT_TIME_PERIOD + DEFAULT_CI_TIME_PERIOD).map{|i| [i[1],i[0]]}]

	DATE_OPERATORS = {
		:time_period => "time_period",
		:date_range  => "date_range",
		:greater_date => "greater_date",
		:lesser_date  => "lesser_date",
		:on_date	  => "on_date",
		:timer_text   => "timer_text",
	}

	BAR_CHART_TYPES = {
		:horizontal_bar => "bar",
		:vertical_bar   => "column"
	}


	REPORT_NAME = {
		:ticket 	=> 'custom_reports.ticket_tab',
		:problem 	=> 'custom_reports.problem_tab',
		:change 	=> 'custom_reports.change_tab',
		:release 	=> 'custom_reports.release_tab',
		:cmdb       => 'custom_reports.assets_tab'
	}


	ITEMS_PER_PAGE = 30 

	PREFETCHS_PER_PAGE = 10 

	BARS_PER_AXIS = 15 

	REPORT_PAGINATE_DATA = {:fetch_size => ITEMS_PER_PAGE, :offset => 0 } #first page

	PREFETCH_PAGINATE_DATA = {:fetch_size => PREFETCHS_PER_PAGE, :offset => 0} #first page

	PREFETCH_FILTER = [{:name=>"created_at", :operator=>"time_period", :value=>"2", :fieldtype=>"default_report_date"}]

	DEFAULT_TICKET_TYPE_FILTER = HashWithIndifferentAccess.new({"name"=>"ticket_type", "fieldtype"=>"def_ticket_type", "operator"=>"is", "value"=>"0"})

	LOCAL_HIT_FIELDS = [:default_subject,:default_description] 
	
	
	REDSHIFT_ID_TO_MODULE = {
        :change => :change_id,
        :problem => :problem_id
      }
            
	ITIL_MODULES = ["change"]
	
	MODULE_VS_MODEL = {
		"change" => "Itil::CustomReports::Facts::Change"
	}
	
	ITIL_CUSTOM_REPORTS_MODULE_VS_QUEUE = {
		"change" => {
			"primary" => "itil_custom_reports_change_notifications", 
			"backup" => "bp_itil_custom_reports_change_notifications"
		}
	}

	DEFAULT_NESTED_FIELDS       = [:default_category]
	DEFAULT_NESTED_COLUMNS      = [:category, :sub_category, :item_category]
	ALLOWED_C_FIELDS_FOR_FILTER = [:custom_dropdown,:nested_field,:custom_checkbox,:custom_date,:custom_number,:custom_decimal] + DEFAULT_NESTED_FIELDS
	ALLOWED_C_FIELDS_FOR_TABLE  = [:custom_number,:custom_date,:custom_decimal,:custom_dropdown,:nested_field,:custom_checkbox] + DEFAULT_NESTED_FIELDS
	NON_PICKABLE_CUSTOM_FIELDS  = [:custom_checkbox,:custom_date,:custom_number,:custom_decimal]

	MODULES_VS_PRIVILEGES = {
	    "ticket" => [:view_ticket_custom_reports, :manage_ticket_custom_reports, :delete_ticket_custom_reports],
	    "change" => [:view_itil_change_custom_reports, :manage_itil_change_custom_reports, :delete_itil_change_custom_reports],
	    "cmdb"  => [:view_cmdb_custom_reports, :manage_cmdb_custom_reports, :delete_cmdb_custom_reports],
	    "default_ticket" => [:view_default_ticket_reports,:view_reports],
	    "contract" => [:view_cmdb_custom_reports, :manage_cmdb_custom_reports, :delete_cmdb_custom_reports]
	}

	MODULE_VS_FEATURE = {
	    "ticket" => :ticket_custom_reporting,
	    "change" => :itil_custom_reporting,
	    "cmdb"  => :cmdb_custom_reporting,
	    "contract" => :contract,
	}

	FEATURE_TICKET_DEFAULT_REPORTS =  {
		business_hours: [
		  ['adv_reports.agent_ticket_summary',           "/reports/1",                            'default_reports.agent_ticket_summary'], 
		  ['adv_reports.group_ticket_summary',           "/reports/2",                            'default_reports.group_ticket_summary']
		],
		advanced_reporting: [
		  ['adv_reports.helpdesk_at_a_glance', "/reports/helpdesk_glance_reports",                'default_reports.helpdesk_at_a_glance']
		],  
		enterprise_reporting: [
		  ['adv_reports.agent_at_a_glance',               "/reports/agent_glance_reports",        'default_reports.agent_at_a_glance'],
		  ['adv_reports.group_at_a_glance',               "/reports/group_glance_reports",        'default_reports.group_at_a_glance'],
		  ['itil.reports.department_at_a_glance',         "/reports/department_glance_reports",   'default_reports.department_at_a_glance', nil, true],
		  ['adv_reports.helpdesk_load_analysis',          "/reports/analysis_reports",            'default_reports.helpdesk_load_analysis'],
		  ['adv_reports.helpdesk_performance_analysis',  "/reports/performance_analysis_reports", 'default_reports.helpdesk_performance_analysis'],
		  ['adv_reports.agent_comparison',               "/reports/agents_comparison_reports",    'default_reports.agent_comparison'],
		  ['adv_reports.group_comparison',               "/reports/groups_comparison_reports",    'default_reports.group_comparison'],
		  ['adv_reports.agent_top_n_analysis',           "/reports/agent_analysis_reports",       'default_reports.agent_top_n_analysis'],
		  ['adv_reports.group_top_n_analysis',           "/reports/group_analysis_reports",       'default_reports.group_top_n_analysis'],
		  ['itil.reports.department_top_n_analysis',      "/reports/departments_analysis_reports",'default_reports.department_top_n_analysis', nil, true]
		],
		timesheets: [
		  ['reports.timesheet_reports.index.title',       "/timesheet_reports",                   'default_reports.timesheet_reports',lambda { User.current.privilege?(:view_time_entries) }]
		],
		surveys: [    
		  ['reports.surveys_title_nav',                   "/survey/reports",                      'default_reports.customer_satisfaction']
		]
	}

  COMPARISON_REPORTS = %w[adv_reports.agent_ticket_summary adv_reports.agent_at_a_glance
                          adv_reports.agent_comparison adv_reports.agent_top_n_analysis].freeze

	ITIL_CUSTOM_REPORT_MODULES = ["problem", "change", "release"]

	MODULE =  [
	          [1, "ticket", 	   "Helpdesk::Ticket",   		    "ticket" 		],#Default Ticket Report
	          [3, "change",		   "Itil::Change",		  			"change_field"  ],
	          [5, "cmdb",   	   "Cmdb::ConfigItem",	   			"cmdb"			],
	          [6, "contract",      "Cmdb::Contract",	            "slm"			],  
	        ]
	MODULE_NAME_BY_KEY = Hash[MODULE.map { |i| [i[0], i[1]] }]
	MODULE_ID_BY_MOD_TYPE = Hash[MODULE.map { |i| [i[3], i[0]] }]
	MODULE_KEY_VS_NAME = Hash[MODULE.map { |i| [i[1], i[0]] }]

    METRIC_GROUPBY = [
    	[:doy, 	:by_date,		nil 					],
    	[:w,	:by_week,		:beginning_of_week      ],
    	[:mon,	:by_month, 		:beginning_of_month 	],
    	[:qtr,	:by_quarter,	:beginning_of_quarter   ]
    ]


 	METRIC_BY_LABEL=Hash[METRIC_GROUPBY.map{|i| [i[0],i[1]]}]
 	METRIC_LABEL_BY_FUNC = Hash[METRIC_GROUPBY.map{|i| [i[0],i[2]]}]

 	REPORT_MODULE_VS_NAMESPACE = {
    "change" => "itil_change",
    "cmdb" => "cmdb",
    "contract" => "contract",
    "ticket" => "ticket"
  }

  	CHECKBOX_OPTIONS = [[1,:selected],[0,:not_selected]]

  	CHECKBOX_OPTIONS_KEY_BY_TEXT = Hash[CHECKBOX_OPTIONS.map{|i| [ i[1], "custom_reports.checkbox.#{i[1]}"]}]

  	#Field Type VS Acutal Type Vs Report DomType Vs Operator Type
  	FIELD_DOMTYPE_MAP = [
  		[:custom_text,		:text,				 	nil, 		   	  		nil 		      ],
  		[:custom_paragraph,	:paragraph,				nil,		   	  		nil 		      ],
  		[:custom_number,	:number,				"number",	   	  		"comparison"      ],
  		[:custom_decimal,	:number,				"number",	   	  		"comparison"      ],
  		[:custom_checkbox,	:checkbox,				"checkbox",	   	  		"checkbox"	 	  ],
  		[:custom_dropdown,	:dropdown,				"custom_select",  		"multi_select" 	  ],
  		[:nested_field,		:dropdown_blank,		"nested_multi_select",	"multi_select"    ],	
  		[:custom_date,		:date,					"date_range",	  		"date_comparison" ],
  		[:default_category, :dropdown_blank,		"nested_multi_select", 	"multi_select" 	  ]
  	]

  	FIELD_TYPE_BY_REP_DOM_TYPE  = Hash[FIELD_DOMTYPE_MAP.map{|i| [i[0],i[2]]}]
  	FIELD_TYPE_BY_OPERATOR_TYPE = Hash[FIELD_DOMTYPE_MAP.map{|i| [i[0],i[3]]}]

  	LINE_CHART_THRESHOLD = 731

  	BAR_CHART_THRESHOLD  = 31

  	ALLOWED_CUSTOM_FIELDS = [:custom_number,:custom_date,:custom_decimal,:custom_dropdown,:custom_checkbox,:custom_bigint,:custom_integer,:nested_field] 

  	SOLUTION_ARTICLE = {
  		change: "https://support.freshservice.com/solution/articles/211566-creating-custom-reports-for-changes",
  		cmdb: "https://support.freshservice.com/support/solutions/articles/216111-custom-reports-for-assets",
  		ticket: "https://support.freshservice.com/support/solutions/articles/222331-custom-reports-for-tickets",
  		contract: "https://support.freshservice.com/support/solutions/articles/216111-custom-reports-for-assets",
			report_deprecated: "https://support.freshservice.com/en/support/solutions/articles/50000004237-migrating-from-the-freshservice-legacy-reports-module-to-the-analytics-module"
  	}

  	FIELDS_CACHED_MODULES = [:change]

  	CUSTOM_REPORTS_PATH = "/itil/custom_reports/%{module_name}/%{item_id}"

 	def self.translate_opertator operator
 		I18n.t("custom_reports.operator.show.#{operator}",:default => "") 
 	end

 	def self.translate_module_name module_name
 		I18n.t(REPORT_NAME[module_name])
 	end

 	def timer_options_list
 		TIMER_TYPES.map{|i| [i[0],I18n.t("custom_reports.operator.timer_types.options.#{i[1]}")] }
 	end

 	def timer_text_label t_type
 		I18n.t("custom_reports.operator.timer_types.options.#{TIMER_TYPES_ID_BY_KEY[t_type.to_i]}")
 	end

	DATA_EXPORTS_PER_USER = 10

	EXPORTER = {
		'pdf' => HelpdeskReports::Export::Itil::PdfExporter,
		'xls' => HelpdeskReports::Export::Itil::XlsExporter,
		'csv' => HelpdeskReports::Export::Itil::CsvExporter
	}

	def category_field? field
    	field.field_type == Helpdesk::TicketField::DEFAULT_CATEGORY
  	end

end
