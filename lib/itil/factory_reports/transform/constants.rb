module Itil::FactoryReports::Transform::Constants

   #Module ID,Module Name, Report Table Name, Object Class(to fetch object), Transformer Class Name, Primary key* 
  # *Primary key for the tables, in case of composite PK :accunt_id id excluded - Used to handle ETL of deleted objects
  MODULE_SPECIFICS = [
    [1,   :ticket,                :helpdesk_ticket,       'Helpdesk::Ticket',               'Ticket',            :ticket_id        ],
    [2,   :problem,               :itil_problem,          'Itil::Problem',                  'Problem',           :problem_id       ],
    [3,   :change,                :itil_change,           'Itil::Change',                   'Change',            :change_id        ],
    [4,   :release,               :itil_release,          'Itil::Release',                  'Release',           :release_id       ],
   
    [5,   :user,                  :helpdesk_user,         'User',                           'User',              :user_id          ],          
    [6,   :user_email,            :helpdesk_user_email,   'UserEmail',                      'UserEmail',         :user_email_id    ],
    [7,   :group,                 :helpdesk_group,        'Group',                          'Group',             :group_id         ],
    [8,   :agent_group,           :helpdesk_agent_group,  'AgentGroup',                     'AgentGroup',        :agent_group_id   ],
    [9,   :department,            :helpdesk_department,   'Itil::Department',               'Department',        :department_id    ],
   
    [10,  :cmdb,                  :cmdb_config_item,      'Cmdb::ConfigItem',               'Cmdb',              :asset_id         ],
    [11,  :cmdb_ci_type,          :cmdb_ci_type,          'Cmdb::CiType',                   'CmdbCiType',        :ci_type_id       ],
    [12,  :cmdb_location,         :cmdb_location,         'Cmdb::Location',                 'CmdbLocation',      :location_id      ],
   
    [13,  :ticket_status,         :ticket_status,         'Helpdesk::TicketStatus',         'Status',            :status_id        ],
    [14,  :problem_status,        :problem_status,        'Itil::Status',                   'Status',            :status_id        ],     
    [15,  :change_status,         :change_status,         'Itil::Status',                   'Status',            :status_id        ],
    [16,  :release_status,        :release_status,        'Itil::Status',                   'Status',            :status_id        ],
   
    [17,  :ticket_field,          :custom_form_field,     'Helpdesk::TicketField',          'CustomFormField',   :field_id         ],
    [18,  :problem_field,         :custom_form_field,     'Itil::CustomFormField',          'CustomFormField',   :field_id         ],
    [19,  :change_field,          :custom_form_field,     'Itil::CustomFormField',          'CustomFormField',   :field_id         ],
    [20,  :release_field,         :custom_form_field,     'Itil::CustomFormField',          'CustomFormField',   :field_id         ],

    [21,  :ticket_cmdb_request,   :ticket_cmdb_request,   'Cmdb::Request',                  'CmdbRequest',       :cmdb_request_id  ],
    [22,  :problem_cmdb_request,  :problem_cmdb_request,  'Cmdb::Request',                  'CmdbRequest',       :cmdb_request_id  ],
    [23,  :change_cmdb_request,   :change_cmdb_request,   'Cmdb::Request',                  'CmdbRequest',       :cmdb_request_id  ],
    [24,  :release_cmdb_request,  :release_cmdb_request,  'Cmdb::Request',                  'CmdbRequest',       :cmdb_request_id  ],

    [25,  :ticket_approval,       :ticket_approval,       'Itil::Approval',                 'ItilApproval',      :itil_approval_id ],
    [26,  :change_approval,       :change_approval,       'Itil::Approval',                 'ItilApproval',      :itil_approval_id ],

    [27,  :tag,                   :helpdesk_tag,          'Helpdesk::Tag',                  'Tag',               :tag_id           ],
    [28,  :ticket_tag_use,        :ticket_tag_map,        'Helpdesk::TagUse',               'TagUses',           :tag_id           ],
    [29,  :user_tag_use,          :user_tag_map,          'Helpdesk::TagUse',               'TagUses',           :tag_id           ],
    
    [30,  :task,                  :itil_task,             'Itil::ItTask',                    'Task',             :itil_task_id     ],
    [31,  :ticket_task,           :ticket_task_map,       'Itil::ItTask',                    'Task',             :task_id          ],
    [32,  :problem_task,          :problem_task_map,      'Itil::ItTask',                    'Task',             :task_id          ],
    [33,  :change_task,           :change_task_map,       'Itil::ItTask',                    'Task',             :task_id          ],
    [34,  :release_task,          :release_task_map,      'Itil::ItTask',                    'Task',             :task_id          ],

    [35,  :ticket_nested_field,   :custom_form_field,     'Helpdesk::NestedTicketField',     'CustomFormField',   :field_id         ],#poly ref only
    [36,  :itil_nested_field,     :custom_form_field,     'Itil::NestedField',               'CustomFormField',   :field_id         ],
    [37,  :catalog_category,      :catalog_category,      'Catalog::Category',               'CatalogCategory',  :category_id      ],
    [38,  :catalog_item,          :catalog_item,          'Catalog::Item',                   'CatalogItem',      :item_id          ],
    [39,  :catalog_item_field,    :catalog_item_field,    'Catalog::ItemField',              'CatalogItemField', :field_id         ],
    [40,  :catalog_nested_field,  :catalog_item_field,    'Catalog::NestedField',            'CatalogItemField', :field_id         ],
    [41,  :catalog_requested_item,  :catalog_requested_item,    'Catalog::RequestedItem',    'CatalogRequestedItem', :requested_item_id],
    [42,  :vendor,                :vendor,           'Itil::Vendor',               'Vendor',           :vendor_id        ],
    # Below there are no models such as Itam::Asset, Itam::Device, Itam::Resource, Itam::BusinessService, these are dummy models just kept for differentiate ITAM models for D42
    [43,  :itam_assets,             :d42_asset,              'Itam::Asset',                    'ItamAsset',        :id],
    [44,  :itam_business_services,             :d42_business_service,              'Itam::BusinessService',                    'ItamBusinessService',        :id],
    [45,  :itam_devices,             :d42_device,              'Itam::Device',                    'ItamDevice',        :id],
    [46,  :itam_resources,             :d42_resource,              'Itam::Resource',                    'ItamResource',        :id]

  ].freeze

  MODULE_ID_BY_NAME      = Hash[MODULE_SPECIFICS.map { |i| [i[1],i[0]] } ]  

  MODULE_BY_TABLE_NAME = Hash[MODULE_SPECIFICS.map { |i| [i[1], i[2]] }]

  MODULE_BY_PRIMARY_KEY = Hash[MODULE_SPECIFICS.map { |i| [i[1], i[5]] }]

  MODULE_BY_KLASS = Hash[MODULE_SPECIFICS.map { |i| [i[1], i[3]] }]

  KLASS_BY_MODULE = MODULE_BY_KLASS.invert

  MODULE_BY_TRANSFORMER_CLASS = Hash[MODULE_SPECIFICS.map { |i| [i[1], i[4]] }]

  TICKET_MODEL = "Helpdesk::Ticket".freeze

  PROBLEM_MODEL = "Itil::Problem".freeze
  
  CHANGE_MODEL = "Itil::Change".freeze
  
  RELEASE_MODEL = "Itil::Release".freeze

  USER_MODEL = "User".freeze

  TICKET_FORM_FIELD   = "Helpdesk::TicketField".freeze

  TICKET_NESTED_FIELD = "Helpdesk::NestedTicketField".freeze

  PROBLEM_FORM_FIELD  = "Itil::ProblemField".freeze

  CHANGE_FORM_FIELD   = "Itil::ChangeField".freeze

  RELEASE_FORM_FIELD  = "Itil::ReleaseField".freeze

  ITIL_FORM_FIELD     = "Itil::CustomFormField".freeze

  ITIL_NESTED_FIELD   = "Itil::NestedField".freeze

  CATALOG_ITEM_FIELD = "Catalog::ItemField".freeze  
  CATALOG_NESTED_FIELD = "Catalog::NestedField".freeze
  CMDB_CUSTOM_FIELD = "Cmdb::CiTypeField".freeze
  CMDB_CUSTOM_NESTED_FIELD = "Cmdb::NestedField".freeze

  CUSTOM_FORM_FIELD = [ :ticket_field, :problem_field, :change_field, :release_field, :catalog_item_field, :catalog_nested_field ]

  CUSTOM_FIELD_MODULE_IDENTIFIERS = {
    TICKET_FORM_FIELD   => :ticket_field,
    TICKET_NESTED_FIELD => :ticket_nested_field,
    PROBLEM_FORM_FIELD  => :problem_field,
    CHANGE_FORM_FIELD   => :change_field,
    RELEASE_FORM_FIELD  => :release_field,
    ITIL_NESTED_FIELD   => :itil_nested_field,
    CATALOG_ITEM_FIELD  => :catalog_item_field,
    CATALOG_NESTED_FIELD => :catalog_nested_field,
    CMDB_CUSTOM_FIELD   => :cmdb_custom_field,
    CMDB_CUSTOM_NESTED_FIELD => :cmdb_custom_nested_field
  }.freeze
  
  EXPLICIT_DESTROY_IDENTIFIERS = [CATALOG_ITEM_FIELD,CATALOG_NESTED_FIELD]
  
  NESTED_FIELD_FEATURES = [
      [1, CATALOG_NESTED_FIELD, "nested_child".freeze, :item_field_id],
      [2, CMDB_CUSTOM_NESTED_FIELD, "nested_child".freeze, :ci_type_field_id ]
  ]
  
  EXPLICIT_NESTED_FIELD_FEATURES = NESTED_FIELD_FEATURES.map {|el| el[1]}
  NESTED_FIELD_BY_FIELD_TYPE = Hash[NESTED_FIELD_FEATURES.map { |i| [i[1], i[2]] }]
  NESTED_FIELD_BY_ITEM_ID = Hash[NESTED_FIELD_FEATURES.map { |i| [i[1], i[3]] }]

  TRANFORM_PATH = 'Itil::FactoryReports::Transform'

  MODEL_BY_CLASSNAME = {
    TICKET_MODEL     => :ticket, 
    PROBLEM_MODEL    => :problem, 
    CHANGE_MODEL     => :change, 
    RELEASE_MODEL    => :release,
    USER_MODEL       => :user
  }.freeze

  POLY_MODEL_BY_CLASSNAME = {
    TICKET_MODEL        => :ticket, 
    PROBLEM_MODEL       => :problem, 
    CHANGE_MODEL        => :change, 
    RELEASE_MODEL       => :release,
    USER_MODEL          => :user,
    TICKET_FORM_FIELD   => :ticket,
    PROBLEM_FORM_FIELD  => :problem,
    CHANGE_FORM_FIELD   => :change,
    RELEASE_FORM_FIELD  => :release
  }.freeze

  REQUESTABLE_TYPES = [TICKET_MODEL, PROBLEM_MODEL, CHANGE_MODEL, RELEASE_MODEL]
  TASKABLE_TYPES    = [TICKET_MODEL, PROBLEM_MODEL, CHANGE_MODEL, RELEASE_MODEL]
  APPROVABLE_TYPES  = [TICKET_MODEL, CHANGE_MODEL] 
  TAGGABLE_TYPES    = [TICKET_MODEL, USER_MODEL]

end
