module Itil::CustomReports::Constants::TicketConstants
  FUTURE_DATE_FIELDS =[]

  #This map includes General Properties as well as Redshift Fields
  #Same constant used during 1) Filter Pre-Transformation, 2) Filter and Field display, 3)Field Post data fetch 4) Chart metrics
  #MAP FORMAT : (Ticket Table Fields VS filter_name(not required) VS RedshiftField Vs FieldType Vs Domtype Vs Filter domtype Vs Filter operatortype)
  GENERAL_PROP_MAP =[
      [:ticket_id,                    :ticket_id,                     :ticket_id,                     "default_ticket_id",             nil        ],
      [:ticket_type,                  :ticket_type,                   :ticket_type,                   "default_ticket_type",           :dropdown  ],
      [:subject,                      :subject,                       :subject,                       "default_subject",               :text      ],
      # [:description,                  :description,                   :description,                   "default_description",           :text      ],
      [:priority,                     :priority,                      :priority,                      "default_priority",              :dropdown  ],
      [:impact,                       :impact,                        :impact,                        "default_impact",                :dropdown  ],
      [:urgency,                      :urgency,                       :urgency,                       "default_urgency",               :dropdown  ],
      [:source,                       :source,                        :source,                        "default_source",                :dropdown  ],
      [:status,                       :status,                        :status,                        "default_status",                :dropdown  ],
      [:group_id,                     :group_id,                      :group_id,                      "default_group",                 :dropdown  ],
      [:department_id,                :department_id,                 :department_id,                 "default_department",            :dropdown  ],
      [:requester_id,                 :requester_id,                  :requester_id,                  "default_requester",             :dropdown  ],
      [:agent_id,                     :agent_id,                      :agent_id,                      "default_agent",                 :dropdown  ],
      [:survey_result,                :survey_result,                 :rating,                        "default_survey_result",         :dropdown  ],
      [:fr_escalated,                 :fr_escalated,                  :fr_escalated,                  "default_fr_escalated",          :checkbox  ],
      [:is_escalated,                 :is_escalated,                  :is_escalated,                  "default_is_escalated",          :checkbox  ],
      [:first_response_status,        :first_response_status,         :first_response_status,         "default_first_response_status", :checkbox  ],
      [:resolution_status,            :resolution_status,             :resolution_status,             "default_resolution_status",     :checkbox  ],
      [:req_email,                    nil,                            nil,                            "default_req_email",             :text      ],
      [:parent_ticket_id,             nil,                            nil,                            "default_parent_ticket_id",      :text      ],

  ]

  USER_PROP_MAP = [
      [:req_location_id,              :req_location_id,               :location_id,                  "default_req_location_id",       :dropdown  ],
  ]

  SR_MAP = [
      [:approval_status,              :approval_status,               :approval_status,               "default_approval_status",       :dropdown  ],
      [:requested_for,                :requested_for,                 :requested_for,                 "default_requester_for",            :dropdown   ],
      [:total_cost,                   :total_cost,                    :total_cost,                    "default_total_cost",               :number     ],
      [:total_qty_requested,          :total_qty_requested,           :total_qty_requested,           "default_total_qty_requested",      :number     ]
  ]

  SR_ITEM_PROP_MAP = [
      [:service_item,                 :service_item,                 :item_id,                        "sr_service_item",              :dropdown],
      [:item_quantity,                :item_quantity,                :item_quantity,                  "sr_item_quantity",             :number  ],
      [:item_stage,                   :item_stage,                   :stage,                          "sr_item_stage",                :dropdown],
  ]
  
  C_ITEM_PROP_MAP = [
      [:service_category,             :service_category,             :category_id,                    "sr_service_category",          :dropdown],
      [:cost,                         :cost,                         :cost,                           "sr_item_cost",                 :number  ],
      [:estimated_delivery,           :estimated_delivery,           :delivery_time,                  "sr_estimated_delivery",        :number  ]  
  ]

  SR_DEFAULT_PROP = SR_ITEM_PROP_MAP + C_ITEM_PROP_MAP 
  
  SR_CHART_PROP = SR_DEFAULT_PROP + [[:cost_per_request,             :cost_per_request,             :cost_per_request,               "sr_requested_cost",            :number  ]]
  
  
  SR_FIELDS_TYPE = SR_DEFAULT_PROP.collect {|i| i[3]}
  
  SR_FILTER_TO_ETL_MAPPING = Hash[(SR_DEFAULT_PROP).map{|i| [i[1], i[2]] }]
  
  #C_ITEM_FILTER_TO_ETL_MAPPING = Hash[(C_ITEM_PROP_MAP).map{|i| [i[1], i[2]] }]
  
  SR_NATIVE_FIELDS_BY_ETL_FIELDS = Hash[(SR_ITEM_PROP_MAP).map{|i| [i[0], i[2]] }]
  
  SR_CHART_NATIVE_FIELDS_BY_ETL_FIELDS = Hash[(SR_CHART_PROP).map{|i| [i[0], i[2]] }]
  
  #C_ITEM_NATIVE_FIELDS_BY_ETL_FIELDS = Hash[(C_ITEM_PROP_MAP).map{|i| [i[0], i[2]] }]

  SR_DEFAULT_FIELDS_BY_ETL_FIELDS = Hash[(SR_DEFAULT_PROP).map{|i| [i[0], i[2]] }]
  
  DEFAULT_TICKET_TYPE_FILTER = HashWithIndifferentAccess.new({"name"=>"ticket_type", "fieldtype"=>"def_ticket_type", "operator"=>"is", "value"=>"0"})

  USER_FILTER_TO_ETL_MAPPING = Hash[(USER_PROP_MAP).map {|i| [i[1],i[2]]}]

  USER_NATIVE_FIELDS_BY_ETL_FIELDS = Hash[(USER_PROP_MAP).map {|i| [i[0],i[2]]}]

  REDSHIFT_PROP_MAP = [
      [:group_reassigned_count,       :group_reassigned_count,        :group_reassigned_count,        "rs_group_reassigned_count",    :number     ],
      [:agent_reassigned_count,       :agent_reassigned_count,        :agent_reassigned_count,        "rs_agent_reassigned_count",    :number     ],
      [:reopened_count,               :reopened_count,                :reopened_count,                "rs_reopened_count",            :number     ],
      [:child_tickets_count,          :child_tickets_count,           :child_tickets_count,           "rs_child_tickets_count",       :number     ],
      [:task_count,                   :task_count,                    :task_count,                    "rs_task_count",                :number     ],
      [:associated_ci_count,          :associated_ci_count,           :associated_ci_count,           "rs_associated_ci_count",       :number     ],
      [:associated_problem,           nil,                            :associated_problem_id, "rs_associated_problem",        :number     ],
      [:associated_change,            nil,                            :associated_change_id,  "rs_associated_change",         :number     ],
      [:change_cause,                 nil,                            :change_cause_id,       "rs_change_cause",              :number     ]

  ]

  DEFAULT_DATES_MAP = [
      [:created_at_date,              :created_at_date,               :created_at_date,               "rs_created_date",              :date       ],
      [:assigned_at_date,             :assigned_at_date,              :assigned_at_date,              "rs_assigned_date",             :date       ],
      [:resolved_at_date,             :resolved_at_date,              :resolved_at_date,              "rs_resolved_date",             :date       ],
      [:closed_at_date,               :closed_at_date,                :closed_at_date,                "rs_closed_date",               :date       ]
  ]

  TIME_FILTERS_MAP =[
      [:due_by_time,                  :due_by_time,                   :due_by_time,                   "rs_due_by_time",               :date      ],
      [:first_response_time,          :first_response_time,           :first_response_time,           "rs_first_response_time",       :hours      ],
      [:last_updated_time,            :last_updated_time,             :last_updated_time,             "rs_last_updated_time",         :hours      ],
      [:first_resp_time_bhrs,         :first_resp_time_bhrs,          :first_resp_time_bhrs,          "rs_first_resp_time_bhrs",      :number     ],
      [:resolution_time_bhrs,         :resolution_time_bhrs,          :resolution_time_bhrs,          "rs_resolution_time_bhrs",      :number     ],
      [:ticket_age,                   :ticket_age,                    :ticket_age,                    "virtual_ticket_age",            :number    ],
      [:elapsed_time,                 :elapsed_time,                  :elapsed_time,                  "virtual_elapsed_time",          :number    ],
      [:avg_response_time,            :avg_response_time,             :avg_response_time_bhrs,        "default_avg_response_time",     :number     ]
  ]

  TICKET_DIMENSIONS = ["user"]

  TICKET_PROP_MAP = GENERAL_PROP_MAP + SR_MAP  + REDSHIFT_PROP_MAP + DEFAULT_DATES_MAP + TIME_FILTERS_MAP

  PRE_SELECTED_FIELDS  = [:ticket_type,:requester_id,:source,:priority]

  DEFAULT_NESTED_FIELDS      = [:default_category]
  ALLOWED_C_FIELDS_FOR_TABLE = [:custom_number,:custom_decimal,:custom_checkbox,:custom_dropdown,:nested_field,:custom_date,:custom_paragraph,:custom_text] + DEFAULT_NESTED_FIELDS

  ALLOWED_COLUMNS_FIELD_TYPE = [:text,:dropdown,:number,:checkbox,:date,:hours] + ALLOWED_C_FIELDS_FOR_TABLE
  ALLOWED_GROUPBY_FIELD_TYPE = [:dropdown,:checkbox,:date] + [:custom_checkbox,:custom_dropdown,:custom_date]
  ALLOWED_CHART_METRIC_FIELD_TYPE = [:custom_number,:custom_decimal]

  FILTER_TO_ETL_MAPPTING      = Hash[(TICKET_PROP_MAP).map{|i| [i[1], i[2]] }]
  NATIVE_FIELDS_BY_ETL_FIELDS = Hash[(TICKET_PROP_MAP).map{|i| [i[0], i[2]] }]

  DEFAULT_DATE_FILTERS = Hash[DEFAULT_DATES_MAP.map{|i| [i[0], i[1]] }]

  DATE_FILTERS = Hash[(DEFAULT_DATES_MAP + TIME_FILTERS_MAP).map{|i| [i[0], i[1]] }]

  SR_FILTERS = Hash[SR_MAP.map{|i| [i[0], i[2]] }]

  MANDATORY_FIELDS = [{:name => "display_id", :label => I18n.t('custom_reports.ticket.field.display_id'),    :field_type => "rs_display_id"}]

  PREFETCH_FILTER = [{:name =>"created_at_date", :operator=>"time_period", :value=>"2", :fieldtype=>"default_report_date"}]

  SC_EAGER_LOAD_FIELDS =  [:total_cost,:total_qty_requested]

  EAGER_LOAD_FIELDS = SC_EAGER_LOAD_FIELDS + [:ticket_id,:group_reassigned_count,:agent_reassigned_count,:reopened_count,
                       :child_tickets_count,:task_count,:associated_ci_count] 

  # Add Fields Key Vs MySQL Table Column Name
  NATIVE_HITS = {
      :display_id         => :display_id,
      :ticket_type        => :ticket_type,
      :priority           => :priority,
      :impact             => :impact,
      :urgency            => :urgency,
      :status             => :status,
      :source             => :source,
      :subject            => :subject,
      :requester_id       => :requester_id,
      :req_email          => :requester_id,
      :agent_id           => :responder_id,
      :group_id           => :group_id,
      :created_at_date    => :created_at,
      :due_by_time        => :due_by,
      :fr_escalated       => :fr_escalated,
      :is_escalated       => :isescalated,
      :last_updated_time  => :updated_at,
      :ticket_age         => :created_at,
      :elapsed_time       => :due_by,
      :category           => :category,
      :sub_category       => :sub_category,
      :item_category      => :item_category,
      :department_id      => :department_id_value
    }

  SR_NATIVE_HITS = {
    :service_item => :item_id,
    :item_quantity => :quantity,
    :item_stage    => :stage
  }

  C_ITEM_NATIVE_HITS = {
    :cost => :cost,
    :estimated_delivery => :delivery_time,
    :service_category => :category_id
  }    

  # Add Fields Key Vs Associative MySQL Table Vs MySQL Column Name
  ASSOC_HITS_MAP =[
      [:survey_result,            :schema_less_ticket,        :st_survey_rating          ], 
      [:approval_status,          :itil_ticket,               :approval_status           ], 
      [:requested_for,            :itil_ticket,               :requested_for             ], 
      [:associated_problem,       :itil_ticket,               :problem_id                ],
      [:associated_change,        :itil_ticket,               :change_id                 ],
      [:change_cause,             :itil_ticket,               :change_cause_id           ],
      [:first_response_time,      :ticket_states,             :first_response_time       ], 
      [:avg_response_time,        :ticket_states,             :avg_response_time_by_bhrs ], 
      [:first_resp_time_bhrs,     :ticket_states,             :first_resp_time_by_bhrs   ], 
      [:resolution_time_bhrs,     :ticket_states,             :resolution_time_by_bhrs   ], 
      [:assigned_at_date,         :ticket_states,             :assigned_at               ], 
      [:resolved_at_date,         :ticket_states,             :resolved_at               ], 
      [:closed_at_date,           :ticket_states,             :closed_at                 ],
      [:first_response_status,    :ticket_states,             :first_response_time       ],
      [:resolution_status,        :ticket_states,             :resolved_at               ],
      [:ticket_age,               :ticket_states,             nil                        ],
      [:elapsed_time,             :ticket_states,             nil                        ],
      [:description,              :ticket_body,           :description               ],
      [:parent_ticket_id,         :major_tickets_association, :major_ticket_id           ],
      [:req_location_id,          :requester,                 :location_id               ],
      [:service_item,             :requested_catalog_items,   :item_id                   ],
      [:item_quantity,            :requested_catalog_items,   :quantity                  ],
      [:cost,                     {:requested_catalog_items => :item},   :cost           ],
      [:estimated_delivery,       {:requested_catalog_items => :item},   :delivery_time  ],
      [:service_category,         {:requested_catalog_items => :item},   :category_id    ],
      [:item_stage,               :requested_catalog_items,   :stage                     ]
  ]

  ASSOC_HITS = Hash[ASSOC_HITS_MAP.map{|i| [i[0], i[1]] }]
  ASSOC_HITS_COLS = Hash[ASSOC_HITS_MAP.map{|i| [i[0], i[2]] }]

  # Involves Native and Associative 
  # first_response_status requires(first_response_time,frDueBy)
  # resolution_status requires (resolved_at,due_by,status)
  DERIVED_COLS = {
    :first_response_status => [:frDueBy], 
    :resolution_status     => [:due_by,:status]
  }

  # ticket age requires (created_at,resolved_at,closed_at)
  # elapsed time requires (due_by_time,resolved_at,closed_at)
  # 1) Filter/Field Vs 2) Redshift Field Vs 3) MySQL Field
  VIRTUAL_HITS_START_DATE_MAP = [
    [:ticket_age,   :created_at_date, :created_at],
    [:elapsed_time, :due_by_time,     :due_by]
  ]

  VIRTUAL_FILTER_START_DATE = Hash[VIRTUAL_HITS_START_DATE_MAP.map{|i| [i[0], i[1]] }]
  VIRTUAL_FIELD_START_DATE = Hash[VIRTUAL_HITS_START_DATE_MAP.map{|i| [i[0], i[2]] }]

  VIRTUAL_HIT_END_DATE = [:resolved_at,:closed_at] 

  VIRTUAL_HITS = [:ticket_age,:elapsed_time]

  CACHE_HITS = [:status,:group_id,:agent_id]

  AFTER_FETCH_HITS = CACHE_HITS + [:department_id,:requester_id,:req_email,:req_location_id,:requested_for,
                                   :associated_problem,:associated_change,:change_cause,:survey_result,
                                   :parent_ticket_id,:service_item,:service_category,:item_stage]

  AFTER_FETCH_HIT_REFERENCES = {
    :req_location_id => :requester_id,
  }

  POST_FETCH_TRANSFORMS = []

  DEFAULT_CHART_METRICS = {
    :group_by  => "priority",
    :time_line => "created_at_date",
    :aggr_on   => "ticket_id",
    :aggr_func => "count"
  }



  #Name Vs Path Vs display label prefix Vs fetch key
  ANCHORED_FIELDS = [
    [:display_id,         "/helpdesk/tickets/", "INC-",   :display_id         ],
    [:parent_ticket_id,   "/helpdesk/tickets/", "",   :parent_ticket_id   ],
    [:associated_problem, "/itil/problems/",    "PRB-",   :associated_problem ],
    [:associated_change,  "/itil/changes/",     "CHN-",   :associated_change  ],
    [:change_cause,       "/itil/changes/",     "CHN-",   :change_cause       ]
  ]

  ESCALATED_OPTIONS = [[1,:escalated],[0,:not_escalated]]
  VIOLATED_OPTIONS = [[1,:violated],[0,:complaint]]

  #field_name vs feature
  FEATURED_FIELDS = {
    :impact              => :priority_matrix,
    :urgency             => :priority_matrix,
    :total_cost          => :service_catalog,
    :total_qty_requested => :service_catalog,
    :service_item         => :service_catalog,
    :service_category => :service_catalog,
    :cost         => :service_catalog,
    :item_quantity => :service_catalog,
    :cost_per_request => :service_catalog,
    :estimated_delivery  => :service_catalog,
    :item_stage          => :service_catalog,
    :associated_problem  => :itil_modules,
    :associated_change   => :itil_modules,
    :change_cause        => :itil_modules,
    :associated_ci_count => :cmdb
    
  }

  def self.sla_violated_options
    VIOLATED_OPTIONS.collect{|i| [i[0], I18n.t("custom_reports.checkbox.#{i[1]}")] }
  end

  def self.escalated_options
    ESCALATED_OPTIONS.collect{|i| [i[0], I18n.t("custom_reports.checkbox.#{i[1]}")] }
  end
  
end