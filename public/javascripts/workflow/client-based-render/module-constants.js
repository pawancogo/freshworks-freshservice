var MODULE_CONSTANTS = {
  alert: 7,
  asset: 5
};

var WORKFLOW_STATES = {
  1: 'active',
  2: 'inactive',
  3: 'draft',
  4: 'archive',
  5: 'in_progress'
};

var WORKFLOW_STATES_ENUM = {
  ACTIVE: 1,
  INACTIVE: 2,
  DRAFT: 3,
  ARCHIVE: 4,
  IN_PROGRESS: 5
};


var NODES_DATA = {
  alert: ['event', 'condition', 'action', 'parser', 'timer', 'webrequest', 'reader', 'orchestration'],
  asset: ['event', 'condition', 'action', 'timer', 'webrequest', 'orchestration']
};

var WORKFLOW_SYSTEM_USER = {
  id: 0,
  name: 'System'
};

var API_PATH = (moduleId) => {
  if (MODULE_CONSTANTS.alert == moduleId || (MODULE_CONSTANTS.asset == moduleId && window.isWaasBasedAssetWorkflow)) {
    return `/api/_/automator`;
  }
  return `${API_V2_PATH}/automation`;
};

var WORKFLOW_APIS = {
  list: (moduleId, workflowType, wsId, perPage, pageNumber) => {
    return `${API_PATH(moduleId)}/ws/${wsId}/module/${moduleId}/workflows?workflow_type=${workflowType}&per_page=${perPage}&page=${pageNumber}`;
  },
  filter: (moduleId, wsId, perPage, pageNumber) => {
    return `${API_PATH(moduleId)}/ws/${wsId}/workflows/filtered_index?per_page=${perPage}&page=${pageNumber}`;
  },
  trashList: (moduleId, wsId, perPage, pageNumber) => {
    return `${API_PATH(moduleId)}/ws/${wsId}/workflows?per_page=${perPage}&page=${pageNumber}`;
  },
  workspaceList: (moduleId, wsId) => {
    return `${API_PATH(moduleId)}/ws/${wsId}/workflows`;
  },
  workflow: (moduleId, wsId, id) => {
    return `${API_PATH(moduleId)}/ws/${wsId}/module/${moduleId}/workflows/${id}`;
  },
  find: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflows',
  reorder: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflows/reorder',
  findById: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}',
  editData: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/metadata',
  createEvent: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/events',
  updateEvent: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/event/{node_id}',
  getEvent: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/event/{event_id}',
  createNode: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/nodes',
  updateNode: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/node/{node_id}',
  getNode: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/node/{node_id}',
  configStore: (module) => {
    var baseUrl = '/api/_/automator/ws/{workspace_id}/module/{module_id}/config/workflow-store';
    if(module === 'asset') {
      return `${baseUrl}?sub_type=${window.workflowAssetType}`
    }

    return baseUrl;
  },
  testAppAction: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/validate_endpoint',
  previewAppAction: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/endpoint_response',
  createVersion: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/create_version',
  feedback:'/feedback',
  getBusinessObjects: '/api/_/business_objects',
  previewReaderData: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/business_object/{business_object_id}/reader_preview',
  checkName:  '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/check_name?q={workflow_name}',
  cloneWf:  '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/clone_workflow',
  getNodesData: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/nodes_data',
  testOrchAction: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/orchestration/test_app_action',
  previewOrchAction: '/api/_/automator/ws/{workspace_id}/module/{module_id}/workflow/{id}/orchestration/test_app_response'
};
const FEEDBACK_WIDGET_URL = "/feedback";

var WORKFLOW_TYPE = {
  1: 'event',
  2: 'schedule',
  3: 'subflow'
};

var WORKFLOW_TYPE_ENUM = {
  EVENT: 1,
  SCHEDULE: 2,
  SUBFLOW: 3
}

var DEFAULT_TIMER_LIMIT = {
  1: {
    min: 30,
    max: 3600,
    unit: I18n.t('js_translations.timer_node.seconds'),
    units: I18n.t('js_translations.timer_node.seconds')
  },
  2: {
    min: 1,
    max: 60,
    unit: I18n.t('js_translations.timer_node.unit.minute'),
    units: I18n.t('js_translations.timer_node.minutes')
  },
  3: {
    min: 1,
    max: 1,
    unit: I18n.t('js_translations.timer_node.unit.hour'),
    units: I18n.t('js_translations.timer_node.hours')
  }
};

var CONFIG_STORE_CONSTANTS = {
  alert: {
    events: [{
      name: 'alert_action',
      domtype: 'dropdown',
      choices: [
        [
          'create',
          I18n.t('js_translations.workflows.events.raised')
        ],
        [
          'update',
          I18n.t('js_translations.workflows.events.updated')
        ]
      ],
      type: 1,
      value: I18n.t('js_translations.workflows.events.alert.name')
    },
    {
      name: 'severity',
      domtype: 'dropdown',
      choices: [],
      type: 2,
      value: I18n.t('js_translations.workflows.events.alert.severity_change')
    },
    {
      name: 'alert_log_created',
      domtype: 'label',
      choices: null,
      type: 0,
      value: I18n.t('js_translations.workflows.events.alert.alert_log_create')
    },
    {
      name: 'state',
      domtype: 'dropdown',
      choices: [],
      type: 2,
      value: I18n.t('js_translations.workflows.events.alert.status_change')
    },
    {
      name: 'alert_acknowledged',
      domtype: 'label',
      choices: null,
      type: 0,
      value: I18n.t('js_translations.workflows.events.alert.acknowledged')
    }],
    associated_dropdown: {
      alert : [
        {
          name: 'alert',
          value: I18n.t('js_translations.workflows.associate_dropdown.alert'),
          privilege: true
        },
        {
          name: 'create_incident',
          value: I18n.t('js_translations.workflows.associate_dropdown.create_incident'),
          privilege: true
        },
        {
          name: 'update_incident',
          value: I18n.t('js_translations.workflows.associate_dropdown.update_incident'),
          privilege: true
        },
        {
          name: 'create_major_incident',
          value: I18n.t('js_translations.workflows.associate_dropdown.create_major_incident'),
          privilege: true
        },
        {
          name: 'update_major_incident',
          value: I18n.t('js_translations.workflows.associate_dropdown.update_major_incident'),
          privilege: true
        },
        {
          name: 'send_email',
          value: I18n.t('js_translations.workflows.associate_dropdown.send_email'),
          custom_view: 'send_email',
          privilege: true
        }
      ]
    },
    associated_actions: [],
    op_list: {},
    op_types: {},
    timer_limit: DEFAULT_TIMER_LIMIT
  },
  asset: {
    device:{
      events: [{
        name: 'device_action',
        domtype: 'dropdown',
        choices: [
          [
            'create',
            I18n.t('js_translations.workflows.events.created')
          ],
          [
            'update',
            I18n.t('js_translations.workflows.events.updated')
          ],
          [
            'destroy',
            I18n.t('js_translations.workflows.events.deleted')
          ]
        ],
        type: 1,
        value: I18n.t('js_translations.workflows.events.device.name')
      }],
      associated_actions: [],
      op_list: {},
      op_types: {},
      associated_dropdown: {
        asset : [
          {
            "name": "asset",
            "value": "Asset",
            "privilege": true
          }
        ]
      },
      timer_limit: DEFAULT_TIMER_LIMIT
    },
    asset:{
      events: [{
        name: 'asset_action',
        domtype: 'dropdown',
        choices: [
          [
            'create',
            I18n.t('js_translations.workflows.events.created')
          ],
          [
            'update',
            I18n.t('js_translations.workflows.events.updated')
          ],
          [
            'destroy',
            I18n.t('js_translations.workflows.events.deleted')
          ]
        ],
        type: 1,
        value: I18n.t('js_translations.workflows.events.asset.name')
      }],
      associated_actions: [],
      op_list: {},
      op_types: {},
      associated_dropdown: {
        asset : [
          {
            "name": "asset",
            "value": "Asset",
            "privilege": true
          }
        ]
      },
      timer_limit: DEFAULT_TIMER_LIMIT
    },
    resource:{
      events: [{
        name: 'resource_action',
        domtype: 'dropdown',
        choices: [
          [
            'create',
            I18n.t('js_translations.workflows.events.created')
          ],
          [
            'update',
            I18n.t('js_translations.workflows.events.updated')
          ],
          [
            'destroy',
            I18n.t('js_translations.workflows.events.deleted')
          ]
        ],
        type: 1,
        value: I18n.t('js_translations.workflows.events.resource.name')
      }],
      associated_actions: [],
      op_list: {},
      op_types: {},
      associated_dropdown: {
        asset : [
          {
            "name": "asset",
            "value": "Asset",
            "privilege": true
          }
        ]
      },
      timer_limit: DEFAULT_TIMER_LIMIT
    }
  }
};

var CUSTOM_VIEW_DATA = {
  send_email: {
    name: 'send_email_to',
    domtype: 'email_select',
    value: I18n.t('js_translations.workflows.send_email')
  }
}

var OP_TYPES = {
  email: [
    'is',
    'is_not',
    'contains',
    'does_not_contain'
  ],
  text: [
    'is',
    'is_not',
    'contains',
    'does_not_contain',
    'any_of',
    'none_of',
    'starts_with',
    'ends_with',
    'is_empty',
    'is_not_empty'
  ],
  checkbox: [
    'selected',
    'not_selected'
  ],
  action: [
    'done',
    'not_done'
  ],
  url: ['valid_url', 'not_valid_url'],
  choicelist: [
    'is',
    'is_not'
  ],
  number: [
    'is',
    'is_not'
  ],
  decimal: [
    'is',
    'is_not'
  ],
  hours: [
    'is',
    'greater_than',
    'less_than',
    'greater_than_or_eql',
    'less_than_or_eql',
    'is_empty',
    'is_not_empty'
  ],
  nestedlist: [
    'is'
  ],
  greater: [
    'greater_than'
  ],
  object_id: [
    'is',
    'is_not'
  ],
  date_time: [
    'during'
  ],
  date: {
    relative_values: [
      'exactly_ago',
      'exactly_away',
      'atleast_ago',
      'atleast_away',
      'not_exactly_ago',
      'not_exactly_away',
      'not_atleast_ago',
      'not_atleast_away'
    ],
    dynamic_values: [
      'is',
      'is_not',
      'greater_than',
      'less_than',
      'greater_than_or_eql',
      'less_than_or_eql',
      'is_empty',
      'is_not_empty'
    ]
  },
  number_for_contacts: [
    'is',
    'is_not',
    'greater_than',
    'less_than',
    'greater_than_or_eql',
    'less_than_or_eql',
    'is_empty',
    'is_not_empty'
  ],
  numeric: [
    'is',
    'is_not',
    'greater_than',
    'less_than',
    'greater_than_or_eql',
    'less_than_or_eql',
    'is_empty',
    'is_not_empty'
  ],
  listArray: [
    'includes_any',
    'does_not_include'
  ],
  belongs_to: [
    'belongs_to'
  ],
  multi_select_text: [
    'is',
    'is_not',
    'contains',
    'does_not_contain',
    'starts_with',
    'ends_with',
    'includes',
    'does_not_include'
  ],
  multi_select_choicelist: [
    'is',
    'is_not',
    'includes',
    'does_not_include'
  ],
  multi_select_object_id: [
    'is',
    'is_not',
    'includes',
    'does_not_include'
  ],
  multi_select_belongs_to: [
    'belongs_to',
    'includes',
    'does_not_include'
  ],
  freddy_suggest: [
    'thanks_note',
    'not_a_thanks_note'
  ],
  multi_dropdown: [
    'includes',
    'does_not_include',
    'is_empty',
    'is_not_empty'
  ],
  reader_multi_select_choicelist: [
    'is',
    'is_not',
    'includes',
    'does_not_include',
    'is_empty',
    'is_not_empty'
  ],
  association_list_array: [
    'is_included',
    'is_not_included'
  ],
  reader: [
    'is',
    'is_not',
    'is_empty',
    'is_not_empty'
  ],
  multi_dropdown_operators: [
    'includes',
    'does_not_include',
    'is_empty',
    'is_not_empty'
  ],
  association: [
    'is_empty',
    'is_not_empty'
  ],
  text_with_list: [
    'is',
    'is_not',
    'contains',
    'does_not_contain',
    'any_of',
    'none_of',
    'starts_with',
    'ends_with',
    'includes_any',
    'does_not_include'
  ]
};

var ALERT_CONDITIONS_MAPPING = {
  resource: {
    domtype: 'text',
    operatortype: 'text'
  },
  metric_name: {
    domtype: 'text',
    operatortype: 'text'
  },
  integration_id: {
    data_url: '/api/_/ams/integrations/autocomplete',
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_object_id',
    choices: []
  },
  node: {
    domtype: 'text',
    operatortype: 'text'
  },
  severity: {
    domtype: 'dropdown',
    operatortype: 'multi_select_text'
  },
  state: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist'
  },
  message : {
    domtype: 'text',
    operatortype: 'text'
  },
  alert_tags: {
    data_url: '/api/_/ams/search/suggest/tags',
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_dropdown',
    choices: []
  },
  acknowledged_by_id: {
    domtype: 'dropdown',
    operatortype: 'multi_select_object_id',
    choices: [],
  },
  acknowledged: {
    domtype: 'text',
    effective_domtype: 'text',
    operatortype: 'action'
  },
  description: {
    domtype: 'text',
    operatortype: 'text'
  },
  service_id: {
    data_url: '/api/_/services',
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_dropdown',
    choices: []
  },
  alert_frequency: {
    domtype: 'special_field',
    target: 'severity',
    module: 'alert',
    rule_type: 'condition',
    is_sibling: true,
    template_path: 'workflow/templates/special-fields/alert-frequency',
    template_wrapper: '.alert-frequency',
    execute_for: ['value']
  },
  custom_text: {
    domtype: 'text',
    operatortype: 'text',
    custom: true
  },
  custom_number: {
    domtype: 'number',
    operatortype: 'number',
    custom: true
  },
  custom_decimal: {
    domtype: 'decimal',
    operatortype: 'decimal',
    custom: true
  },
  custom_date_time: {
    domtype: 'date',
    operatortype: 'date',
    custom: true
  },
  custom_url: {
    domtype: 'url',
    operatortype: 'url',
    custom: true
  }
};

var ALERT_ACTIONS_MAPPING = {
  state: {
    domtype: 'dropdown',
    choices: []
  },
  add_note: {
    domtype: 'note',
    choices: []
  },
  acknowledged: {
    type: 0
  },
  suppressed: {
    type: 0
  },
  custom_text: {
    domtype: 'text'
  },
  custom_paragraph: {
    domtype: 'text'
  },
  custom_checkbox: {
    domtype: 'checkbox'
  },
  custom_number: {
    domtype: 'number'
  },
  custom_decimal: {
    domtype: 'decimal'
  },
  custom_dropdown: {
    domtype: 'dropdown',
    choices: []
  },
  custom_date_time: {
    domtype: 'date',
    handler: "date",
    effective_domtype: "date_time",
    field_type: "custom_date"
  },
  custom_url: {
    domtype: 'url'
  }
};

const ASSET_ACTIONS_MAPPING = {
  device: {
    status: {
      domtype: "dropdown",
      choices: []
    },
    user_id: {
      domtype: "autocomplete",
      data_url: "/search/autocomplete/requesters",
      choices: null
    },
    department_id: {
      domtype: "autocomplete",
      data_url: "/search/autocomplete/departments",
      choices: null
    },
    agent_id: {
      domtype: 'dropdown',
      choices: [],
      unique_action: true
    },
    group_id: {
      domtype: 'dropdown',
      choices: [],
      unique_action: true,
    },
    service_level: {
      domtype: "autocomplete",
      data_url: "/api/_/itam/servicelevel/autocomplete",
    }
  },
  asset: {
    building_name: {
      domtype: "autocomplete",
      data_url: "/api/_/itam/building/autocomplete",
    },
    user_id: {
      domtype: "autocomplete",
      data_url: "/search/autocomplete/requesters",
      choices: null
    },
    department_id: {
      domtype: "autocomplete",
      data_url: "/search/autocomplete/departments",
      choices: null
    },
    agent_id: {
      domtype: 'dropdown',
      choices: [],
      unique_action: true
    },
    group_id: {
      domtype: 'dropdown',
      choices: [],
      unique_action: true,
    },
  },
  resource: {
    user_id: {
      domtype: "autocomplete",
      data_url: "/search/autocomplete/requesters",
      choices: null
    },
    department_id: {
      domtype: "autocomplete",
      data_url: "/search/autocomplete/departments",
      choices: null
    },
    agent_id: {
      domtype: 'dropdown',
      choices: [],
      unique_action: true
    },
    group_id: {
      domtype: 'dropdown',
      choices: [],
      unique_action: true,
    },
  }
}

var TICKETS_ACTIONS_MAPPING = {
  default_priority: {
    domtype: 'dropdown'
  },
  default_impact: {
    domtype: 'dropdown'
  },
  default_urgency: {
    domtype: 'dropdown'
  },
  default_status: {
    domtype: 'dropdown'
  },
  default_department: {
    domtype: 'dropdown'
  },
  default_category: {
    domtype: 'nested_field'
  },
  subject: {
    domtype: 'text'
  },
  add_note: {
    domtype: 'note',
    choices: [],
    data_url: '/api/_/search/autocomplete/agents'
  },
  add_tag: {
    domtype: 'text',
    choices: [
      [
        '',
        'None'
      ]
    ]
  },
  default_group: {
    name: 'group_id',
    domtype: 'dropdown'
  },
  default_agent: {
    name: 'responder_id',
    domtype: 'dropdown'
  },
  custom_text: {
    domtype: 'text'
  },
  custom_paragraph: {
    domtype: 'paragraph'
  },
  custom_checkbox: {
    domtype: 'checkbox'
  },
  custom_number: {
    domtype: 'number'
  },
  custom_decimal: {
    domtype: 'decimal'
  },
  custom_dropdown: {
    domtype: 'dropdown',
    choices: []
  },
  nested_field: {
    domtype: 'nested_field'
  },
  custom_multi_select_dropdown: {
    domtype: 'multiple_select',
    choices: []
  },
  custom_date: {
    domtype: 'date'
  },
  custom_lookup: {
    domtype: 'dropdown'
  },
  custom_multi_lookup: {
    domtype: 'multiple_select',
  },
  conditional_checkbox: {
    domtype: 'special_field',
    target: 'status',
    module: 'alert',
    rule_type: 'action',
    is_sibling: true,
    apiAttribute:'check_resolved',
    labelKey:'js_translations.workflows.special_fields.check_resolve_for_all_alerts.label',
    fieldVisibilityFor:['update_incident', 'update_major_incident'],
    defaultValue:false,
    template_path: 'workflow/templates/special-fields/conditional_checkbox',
    template_wrapper: '.conditional-checkbox',
    execute_for: ['value']
  }
};

var TICKETS_ACTION_ORDER = {
  ticket_set: [
    'default_priority',
    'default_impact',
    'default_urgency',
    'default_status',
    'default_department',
    'default_category',
    'conditional_checkbox'
  ],
  ticket_add: [
    'subject',
    'add_note',
    'add_tag'
  ],
  assign_to: [
    'default_group',
    'default_agent'
  ]
};

var ACTION_SECTIONS = [
  'ticket_set',
  'ticket_add',
  'assign_to',
  'custom_fields'
];

var ALERTS_ASSOCIATIONS_MAP = {
  create_incident: ACTION_SECTIONS,
  create_major_incident: ACTION_SECTIONS,
  update_incident: ACTION_SECTIONS,
  update_major_incident: ACTION_SECTIONS
};

var ALERTS_ACTION_ORDER = [
  'state',
  'acknowledged',
  'add_note',
  'suppressed'
]

ASSET_EMAIL_ACTIONS = [
  {
    "name": "send_email_to",
    "value": "Send Email to",
    "domtype": "email_select",
    "choices": []
  },
  {
    "name": "send_email_to_agent",
    "value": "Send Email to Managed by",
    "domtype": "email_select",
    "choices": [
      [
        0,
        "Managed By"
      ]
    ],
    "type": 0
  },
  {
    "name": "send_email_to_group",
    "value": "Send Email to Managed by Group",
    "domtype": "email_select",
    "choices": [
      [
        0,
        "Managed By Group"
      ]
    ],
    "type": 0
  },
  {
    "name": "itil_email_to_requester",
    "value": "Send Email to Used by",
    "domtype": "email",
    "type": 0
  }
]

var ASSET_ACTION_ORDER = {
  device: [
    'status',
    'department_id',
    'agent_id',
    'user_id',
    'group_id',
    'service_level',
    'send_email_to',
    'send_email_to_agent',
    'send_email_to_group',
    'itil_email_to_requester'
  ],
  asset: [
    'building_name',
    'department_id',
    'agent_id',
    'user_id',
    'group_id',
    'send_email_to',
    'send_email_to_agent',
    'send_email_to_group',
    'itil_email_to_requester'
  ],
  resource: [
    'department_id',
    'agent_id',
    'user_id',
    'group_id',
    'send_email_to',
    'send_email_to_agent',
    'send_email_to_group',
    'itil_email_to_requester'
  ]
}

var FEEDBACK_MODULES = {
  feedBackURL :'',
  alert: {
    header: {
      title: I18n.t('js_translations.workflows.feedback_widget.alert.title'),
      description:I18n.t('js_translations.workflows.feedback_widget.alert.description', { name: 'Chaitanya' })
    },
    input: {
      label: I18n.t('js_translations.workflows.feedback_widget.input_label'),
      placeholder: I18n.t('js_translations.workflows.feedback_widget.input_placeholder')
    },
    action_btn_labels: {
      primary: I18n.t('js_translations.workflows.feedback_widget.action_btn_labels.primary'),
      secondary: I18n.t('js_translations.workflows.feedback_widget.action_btn_labels.secondary')
    },
    default_request_params: {
      feedback_subject: '[Alert workflow automator - Feedback widget] : ',
      feedback_msg: ''
    }
  },
  asset: {
    header: {
      title: I18n.t('js_translations.workflows.feedback_widget.asset.title'),
      description:I18n.t('js_translations.workflows.feedback_widget.asset.description', { name: 'Chaitanya' })
    },
    input: {
      label: I18n.t('js_translations.workflows.feedback_widget.input_label'),
      placeholder: I18n.t('js_translations.workflows.feedback_widget.input_placeholder')
    },
    action_btn_labels: {
      primary: I18n.t('js_translations.workflows.feedback_widget.action_btn_labels.primary'),
      secondary: I18n.t('js_translations.workflows.feedback_widget.action_btn_labels.secondary')
    },
    default_request_params: {
      feedback_subject: '[Inventory workflow automator - Feedback widget] : ',
      feedback_msg: ''
    }
  }
}

var MULTI_SELECT_SETTERS = {
  add: {
    name_prefix: 'append___',
    setter: 'add_to_ms'
  },
  remove: {
    name_prefix: 'remove___',
    setter: 'remove_from_ms'
  },
  set: {
    name_prefix: '',
    setter: 'update_to_ms'
  }
}

var SINGLE_SELECT_SETTERS = {
  set: {
    setter: 'update_to_lf'
  }
}


var DEVICE_CONDITIONS_MAPPING = {
  device_name: {
    domtype: 'text',
    operatortype: 'text'
  },
  device_type: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  in_service: {
    domtype: 'dropdown',
    operatortype: 'choicelist',
    "choices": [{
      value: "True",id: "true"
    }, {
      value:"False", id:"false"
    }]
  },
  physical_subtype: {
    data_url:"/api/_/itam/physicalsubtype/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  virtual_subtype: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  first_added: {
    domtype: 'date',
    operatortype: 'choicelist'
  },
  last_edited: {
    domtype: 'date',
    operatortype: 'choicelist'
  },
  last_changed: {
    domtype: 'date',
    operatortype: 'choicelist'
  },
  device_alias: {
    data_url:"/api/_/itam/devicealias/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  service_level: {
    data_url:"/api/_/itam/servicelevel/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  memory_size_unit: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  disk_count:{
    domtype: 'number',
    operatortype: 'choicelist',
  },
  disk_size:{
    domtype: 'number',
    operatortype: 'choicelist',
  },
  disk_size_unit: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  raid_type: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  bios_version: {
    domtype: 'text',
    operatortype: 'text'
  },
  bios_release_date: {
    domtype: 'date',
    operatortype: 'choicelist'
  },
  os_version: {
    domtype: 'text',
    operatortype: 'text'
  },
  status: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  region: {
    domtype: 'text',
    operatortype: 'text'
  },
  agent_id: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist'
  },
  user_id: {
      domtype: "autocomplete_multiple_select",
      data_url: "/search/autocomplete/requesters",
      operatortype: 'multi_select_choicelist',
      choices: []
  },
  group_id: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist'
  },
  department_id: {
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    data_url: "/search/autocomplete/departments",
    choices: []
  },
};

var ASSET_TYPE_CONDITION_MAPPING = {
  asset_name: {
    domtype: 'text',
    operatortype: 'text'
  },
  service_level: {
    data_url:"/api/_/itam/assetservicelevel/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  customer_name: {
    data_url:"/api/_/itam/customer/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  building_name: {
    data_url:"/api/_/itam/building/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  storage_room_name: {
    data_url:"/api/_/itam/storageroom/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  asset_type: {
    data_url:"/api/_/itam/assettype/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  vendor_name: {
    data_url:"/api/_/itam/vendor/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  module_host: {
    domtype: 'text',
    operatortype: 'text'
  },
  module_slot: {
    domtype: 'number',
    operatortype: 'choicelist'
  },
  rack_name: {
    data_url:"/api/_/itam/rack/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  numbering_start_from: {
    domtype: 'number',
    operatortype: 'choicelist'
  },
  size: {
    domtype: 'number',
    operatortype: 'choicelist'
  },
  depth: {
    domtype: 'dropdown',
    operatortype: 'choicelist',
    choices: [
      {
        id: 1,
        value: "Full Depth"
      },
      {
        id: 2,
        value: "Half Depth"
      }
  ]
  },
  last_changed: {
    domtype: 'date',
    operatortype: 'choicelist'
  },
  agent_id: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist'
  },
  user_id: {
    domtype: "autocomplete_multiple_select",
    data_url: "/search/autocomplete/requesters",
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  group_id: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist'
  },
  department_id: {
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    data_url: "/search/autocomplete/departments",
    choices: []
  }
};

var RESOURCE_CONDITIONS_MAPPING = {
  resource_name: {
    domtype: 'text',
    operatortype: 'text'
  },
  vendor_resource_subtype: {
    domtype: 'text',
    operatortype: 'text'
  },
  vendor_resource_type: {
    domtype: 'text',
    operatortype: 'text'
  },
  zone: {
    domtype: 'text',
    operatortype: 'text'
  },
  region: {
    domtype: 'text',
    operatortype: 'text'
  },
  in_service: {
    domtype: 'dropdown',
    operatortype: 'choicelist',
    "choices": [{
      value: "True",id: "true"
    }, {
      value:"False", id:"false"
    }]
  },
  service_level: {
    data_url:"/api/_/itam/servicelevel/autocomplete",
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    choices: []
  },
  first_added: {
    domtype: 'date',
    operatortype: 'choicelist'
  },
  last_changed: {
    domtype: 'date',
    operatortype: 'choicelist'
  },
  last_edited: {
    domtype: 'date',
    operatortype: 'choicelist'
  },
  agent_id: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist'
  },
  group_id: {
    domtype: 'dropdown',
    operatortype: 'multi_select_choicelist'
  },
  department_id: {
    domtype: 'autocomplete_multiple_select',
    operatortype: 'multi_select_choicelist',
    data_url: "/search/autocomplete/departments",
    choices: []
  },
  user_id: {
    domtype: "autocomplete_multiple_select",
    data_url: "/search/autocomplete/requesters",
    operatortype: 'multi_select_choicelist',
    choices: []
  },
};


const ASSET_CONDITIONS_MAPPING = {
  device: DEVICE_CONDITIONS_MAPPING,
  asset: ASSET_TYPE_CONDITION_MAPPING,
  resource: RESOURCE_CONDITIONS_MAPPING
}
