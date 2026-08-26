module Itil::CustomReports::Constants::ChangeConstants

      MYSQL_TO_ETL_MAPPING = {
        :account_id              => :account_id,
        :change_id               => :change_id,
        :display_id              => :display_id,
        :requester_id            => :requester_id,
        :owner_id                => :owner_id,
        :group_id                => :group_id,
        :release_id              => :release_id,
        :priority                => :priority,
        :impact                  => :impact,
        :status                  => :status,
        :risk                    => :risk,
        :change_type             => :change_type,
        :verb                    => :verb,
        :previouse_object_id     => :previouse_object_id,
        :actor_id                => :actor_id,
        :ingest_timestamp        => :ingest_timestamp,
        :ingest_date             => :ingest_date,
        :approval_status         => :approval_status,
        :planned_start_date      => :planned_start_date,
        :planned_end_date        => :planned_end_date,
        :assigned_at_date        => :assigned_at_date,
        :planning_at_date        => :planning_at_date,
        :approval_at_date        => :approval_at_date,
        :pending_release_at_date => :pending_release_at_date,
        :pending_review_at_date  => :pending_review_at_date,
        :closed_at_date          => :closed_at_date,
        :time_to_close_in_bhrs   => :time_to_close_in_bhrs,
        :time_to_close_in_chrs   => :time_to_close_in_chrs
      }

      #Report Filters vs Redshift Fields 
      FILTER_TO_ETL_MAPPTING = {
        :status             => :status,
        :priority           => :priority,
        :impact             => :impact,
        :risk               => :risk,
        :change_type        => :change_type,
        :approval_status    => :approval_status,
        :owner_id           => :owner_id,
        :group_id           => :group_id,
        :requester_id       => :requester_id,
        :planned_start_date => :planned_start_date,
        :planned_end_date   => :planned_end_date,
        :created_at         => :created_at,
        :assigned_at        => :assigned_at,
        :planning_at        => :planning_at,
        :approval_at        => :approval_at,
        :pending_release_at => :pending_release_at,
        :pending_review_at  => :pending_review_at,
        :closed_at          => :closed_at
      }



    # MySQL fields vs Redshift Fields vs Label
    FIELDS_TO_ETL_MAPPING = [
      [:created_at,                                   :created_at,                                   'custom_reports.changes.filter.created_at'                         ],
      [:planned_start_date,                           :planned_start_date,                           'custom_reports.changes.filter.planned_start_date'                 ],
      [:planned_end_date,                             :planned_end_date,                             'custom_reports.changes.filter.planned_end_date'                   ],
      [:change_id,                                    :change_id,                                    'custom_reports.changes.changes'                                   ],
      [:display_id,                                   :display_id,                                   'custom_reports.changes.display_id'                                ],       
      [:status,                                       :status,                                       'custom_reports.changes.status'                                    ],
      [:priority,                                     :priority,                                     'custom_reports.changes.priority'                                  ], 
      [:impact,                                       :impact,                                       'custom_reports.changes.impact'                                    ], 
      [:risk,                                         :risk,                                         'custom_reports.changes.risk'                                      ], 
      [:change_type,                                  :change_type,                                  'custom_reports.changes.change_type'                               ], 
      [:approval_status,                              :approval_status,                              'custom_reports.changes.approval_status'                           ], 
      [:requester,                                    :requester_id,                                 'custom_reports.changes.requester'                                 ], 
      [:agent,                                        :owner_id,                                     'custom_reports.changes.agent'                                     ], 
      [:group,                                        :group_id,                                     'custom_reports.changes.group'                                     ],
      [:release_id,                                   :release_id,                                   'custom_reports.changes.release'                                   ], 
      [:assigned_at,                                  :assigned_at,                                  'custom_reports.changes.filter.assigned_at'                        ], 
      [:planning_at,                                  :planning_at,                                  'custom_reports.changes.planning_at'                               ],
      [:approval_at,                                  :approval_at,                                  'custom_reports.changes.approval_at'                               ],
      [:pending_release_at,                           :pending_release_at,                           'custom_reports.changes.pending_release_at'                        ], 
      [:pending_review_at,                            :pending_review_at,                            'custom_reports.changes.pending_review_at'                         ], 
      [:closed_at,                                    :closed_at,                                    'custom_reports.changes.filter.closed_at'                          ], 
      #[:time_to_close_in_bhrs,                       :action_in_bhrs,                               'custom_reports.changes.time_to_close_in_bhrs'                     ], 
      [:time_to_close_in_chrs,                        :time_to_close_in_chrs,                        'custom_reports.changes.time_to_close_in_chrs'                     ],     
      [:associated_problems_count,                    :associated_problems_count,                    'custom_reports.changes.associated_problems_count'                 ], 
      [:associated_incidents_initiating_count,        :associated_incidents_initiating_count,        'custom_reports.changes.associated_incidents_initiating_count'     ],
      [:associated_incidents_caused_due_to_count,     :associated_incidents_caused_due_to_count,     'custom_reports.changes.associated_incidents_caused_due_to_count'  ],
      [:associated_ci_count,                          :associated_ci_count,                          'custom_reports.changes.associated_ci_count'                       ] 

    ]

    ETL_FIELDS_BY_NATIVE_FIELDS = Hash[*FIELDS_TO_ETL_MAPPING.map { |i| [i[0], i[1]] }.flatten]
    NATIVE_FIELDS_BY_ETL_FIELDS = Hash[*FIELDS_TO_ETL_MAPPING.map { |i| [i[1], i[0]] }.flatten]
    FIELD_NAME_BY_ETL     = Hash[*FIELDS_TO_ETL_MAPPING.map { |i| [i[1], i[2]] }.flatten]
    
      
      
      DATE_DIMENSION_COLUMNS = [:created_at]

      CALCULATION_COLUMNS = {
        :change_fact => [ :associated_problems_count, :associated_incidents_initiating_count,:associated_incidents_caused_due_to_count, :associated_ci_count, 
                              :time_to_close_in_bhrs]
      }

      CONVERSION_COLUMNS = [:requester_id,:owner_id,:group_id,:priority,:impact,:status,:risk,:change_type,:approval_status,:display_id]

      DATE_FILTERS = [:created_at,:assigned_at,:planning_at,:approval_at,:pending_release_at,:pending_review_at,:closed_at,:planned_start_date,:planned_end_date]

      PRE_SELECTED_FIELDS  = ["display_id","status","priority","impact","risk"]

      POST_FETCH_TRANSFORMS = [:time_to_close_in_chrs]

      FUTURE_DATE_FIELDS = [:planned_start_date,:planned_end_date]

      #Post transform constants
      EAGER_LOAD_FIELDS = [:change_id,:time_to_close_in_chrs,:associated_problems_count,:associated_incidents_initiating_count,:associated_incidents_caused_due_to_count,:associated_ci_count]
    
      #Change Fields Vs Itil::Change field name space
    NATIVE_HITS = {
      :status           => :status,
      :priority         => :priority,
      :impact           => :impact,
      :risk             => :risk,
      :change_type      => :change_type,
      :approval_status  => :approval_status,
      :subject          => :subject,
      :created_at       => :created_at,
      :planned_start_date => :planned_start_date,
      :planned_end_date => :planned_end_date,
      :requester        => :requester_id,
      :group            => :group_id,
      :agent            => :owner_id,
      :release_id       => :release_id,
      :display_id       => :display_id,
      :category         => :category,
      :sub_category     => :sub_category,
      :item_category    => :item_category
    }




    ASSOC_HITS  = {
      :requester   => :requester,
      :assigned_at => :change_state,
      :closed_at   => :change_state,
      :release_id  => :release,
      :description => :change_body
    }

    CACHE_HITS = [:status,:group,:agent]


    DEFAULT_CHART_METRICS = {
      :group_by  => "priority",
      :time_line => "created_at",
      :aggr_on   => "change_id",
      :aggr_func => "count"
    }

    #Name Vs Path Vs display label prefix Vs fetch key
    ANCHORED_FIELDS = [
      [:display_id,  "/itil/changes/", "CHN-", :display_id]
    ]
  
end