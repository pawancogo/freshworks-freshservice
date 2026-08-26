module FsRabbitMq::Constants

  CONNECTION_TIMEOUT = 0.5

  CRUD = ['create', 'update', 'destroy']

  CRUD_COMBINATIONS = [
    [:create,                  [CRUD[0]],                  1],
    [:update,                  [CRUD[1]],                  2],
    [:destroy,                 [CRUD[2]],                  3],
    [:create_and_update,    [CRUD[0], CRUD[1]],            4],
    [:create_and_destroy,   [CRUD[0], CRUD[2]],            5],
    [:update_and_destroy,   [CRUD[1], CRUD[2]],            6],
    [:all,                       CRUD,                     7]
  ]

  CRUD_KEYS_BY_TOKEN = Hash[*CRUD_COMBINATIONS.map {|c| [c[0], c[2]] }.flatten ]
  CRUD_NAMES_BY_KEY = Hash[*CRUD_COMBINATIONS.map {|c| [c[2], c[1]] }.flatten(1) ]
  CRUD_NAMES_STRINGS_BY_KEY = Hash[*CRUD_COMBINATIONS.map {|c| [c[2], c[1].join(",")] }.flatten(1) ]
  CRUD_TOKENS_BY_NAME = Hash[*CRUD_COMBINATIONS.map {|c| [c[0], c[1]] }.flatten(1) ]

  MODELS = [
    [ "change",               CRUD_KEYS_BY_TOKEN[:all] ,                     "change"         ],
    [ "cmdb",                 CRUD_KEYS_BY_TOKEN[:all] ,                     "cmdb"           ],
    [ "account",              CRUD_KEYS_BY_TOKEN[:destroy],                  "account"        ],
    [ "department",           CRUD_KEYS_BY_TOKEN[:all] ,                     "department"     ],
    [ "user",                 CRUD_KEYS_BY_TOKEN[:all] ,                     "user"           ],
    [ "task",                 CRUD_KEYS_BY_TOKEN[:all] ,                     "task"           ],
    [ "group",                CRUD_KEYS_BY_TOKEN[:all] ,                     "group"          ],
    [ "problem",              CRUD_KEYS_BY_TOKEN[:all] ,                     "problem"        ],
    [ "release",              CRUD_KEYS_BY_TOKEN[:all] ,                     "release"        ],
    [ "contract",             CRUD_KEYS_BY_TOKEN[:all],                      "contract"       ],
    [ "contract_renewal",     CRUD_KEYS_BY_TOKEN[:all],                      "contract"       ],
    [ "cmdb_location",        CRUD_KEYS_BY_TOKEN[:all],                      "cmdb_location"  ],
    [ "cmdb_ci_type",         CRUD_KEYS_BY_TOKEN[:all],                      "cmdb_ci_type"   ],
    [ "ticket_status",        CRUD_KEYS_BY_TOKEN[:all],                      "ticket_status"  ],
    [ "status",               CRUD_KEYS_BY_TOKEN[:all],                      "status"         ],
    [ "user_email",           CRUD_KEYS_BY_TOKEN[:all] ,                     "user_email"     ],
    [ "agent_group",          CRUD_KEYS_BY_TOKEN[:all] ,                     "agent_group"    ],
    [ "tag",                  CRUD_KEYS_BY_TOKEN[:all] ,                     "tag"            ],
    [ "tag_use",              CRUD_KEYS_BY_TOKEN[:all] ,                     "tag_use"        ],
    [ "cmdb_request",         CRUD_KEYS_BY_TOKEN[:all] ,                     "cmdb_request"   ],
    [ "approval",             CRUD_KEYS_BY_TOKEN[:all] ,                     "approval"       ],
    [ "catalog_category",     CRUD_KEYS_BY_TOKEN[:all] ,                     "catalog_category"],
    [ "catalog_item",         CRUD_KEYS_BY_TOKEN[:all] ,                     "catalog_item"],
    [ "catalog_requested_item", CRUD_KEYS_BY_TOKEN[:all] ,                     "catalog_requested_item"],
    [ "agent",                CRUD_KEYS_BY_TOKEN[:all] ,                     "agent"     ],
  ]

  ETL_MODELS = ['change', 'cmdb', 'account']
  # If the exchange mapping values ("ticket", "customer") is changed, please make sure that the changes
  # are made in exchanges folder also. Because using the below mapping,
  # we are dynamically finding the exchange and sending the msg
  MODEL_TO_EXCHANGE_MAPPING = Hash[*MODELS.map { |m| [m[0], m[2]] }.flatten]

  MODELS_ACTIONS_TO_PUBLISH = Hash[*MODELS.map { |m| [m[0], m[1]] }.flatten]

  REPORTS_CHANGE_KEYS = Itil::CustomReports::Constants::CommonChangeConstants::CHANGE_COLUMNS.collect {|col| col[0].to_s}

  REPORTS_CMDB_KEYS = Itil::CustomReports::Constants::CommonCmdbConstants::CMDB_CI_COLUMNS.collect {|col| col[0].to_s}

  #CUSTOM_REPORT_MSG_TYPES constant also used for collaboration model check
  CUSTOM_REPORT_MSG_TYPES = [:ticket, :ticket_state, :note, :schema_less_note, :change, :cmdb, :contract, :user,:location_user, :agent]

  FACTORY_REPORT_MODULES = [ :ticket, :ticket_nested_field, :ticket_custom_field, :ticket_state, :note, :schema_less_note, :ticket_status,
                         :problem, :change, :release, :status, :approval, :task,
                         :cmdb_location, :cmdb, :cmdb_request, :cmdb_ci_type,
                         :user,:agent, :user_email, :group, :agent_group, :department, :tag, :tag_use,
                         :problem_field, :change_field, :release_field, :ticket_field,:itil_nested_field, :catalog_category,:catalog_item, :catalog_item_field, :catalog_nested_field,
                         :requested_item,:cmdb_custom_field, :cmdb_custom_nested_field
                        ]

  MODEL_NAME_TWEAK = {
    "config_item"      => "cmdb",
    "it_task"          => "task",
    "contract_renewal" => "contract",
    "ci_type"          => "cmdb_ci_type",
    "location"         => "cmdb_location",
    "request"          => "cmdb_request"
  }

  #Team Huddle
  COLLABORATION_USER_KEYS = ["id", "account_id", "name", "job_title", "email", "mobile", "phone", "created_at", "deleted", "helpdesk_agent"]

end