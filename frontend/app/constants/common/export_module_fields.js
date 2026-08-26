const PCR_COMMON_STATUS_OPTIONS = {
  'created_at'    : { id: 'created_at', label: 'fs.common.export_fields.created_time' },
  'closed_at'     : { id: 'closed_at', label: 'fs.common.export_fields.closed_time' }
};

const STATUS_OPTIONS = {
  change: {
    ...PCR_COMMON_STATUS_OPTIONS
  },
  problem: {
    ...PCR_COMMON_STATUS_OPTIONS
  },
  ticket: {
    'created_at'    : { id: 'created_at', label: 'fs.common.export_fields.created_time' },
    'resolved_at'   : { id: 'resolved_at', label: 'fs.common.export_fields.resolved_time' },
    'closed_at'     : { id: 'closed_at', label: 'fs.common.export_fields.closed_time' }
  },
	release: {
    ...PCR_COMMON_STATUS_OPTIONS,
		'closed_at': { id: 'completed_at', label: 'fs.common.export_fields.completed_time' }
  }
};

const RANGE_OPTIONS = {
  'lastMonth' : { id: 30, label: 'fs.common.export_fields.last_month' },
  'lastWeek'  : { id: 7, label: 'fs.common.export_fields.last_week' },
  'yesterday' : { id: 1, label: 'fs.common.export_fields.from_yesterday' },
  'setDate'   : { id: 4, label: 'fs.common.export_fields.set_date' }
};

const EXPORT_FORMAT_TYPES = [
  { id: 'csv', label: 'fs.common.export_fields.csv_option' },
  { id: 'xlsx', label: 'fs.common.export_fields.excel_option' }
];

const EXPORT_EXCLUDED_FIELDS = {
  change: {
    'customContent'     : 'custom_content'
  },
  problem: {},
  ticket: {
    'requester'         : 'default_requester',
    'customContent'     : 'custom_content'
  },
	release: {},
};

const PCR_FIELDS_NAME_ALIAS = {
  'agent'             : 'owner',
  'status'            : 'status_name',
  'priority'          : 'priority_name',
  'source'            : 'source_name',
  'department'        : 'department_name',
  'group'             : 'group_name',
  'assigned_to'       : 'owner',
  'impact'            : 'impact_name',
  'display_id'        : 'display_id',
  'requester'         : 'requester_info',
  'created_at_date'   : 'created_at',
  'closed_at_date'    : 'closed_at',
  'updated_at_date'   : 'updated_at',
  'ticket_subject'    : 'subject',
  'workspace_id'      : 'workspace_name',
  'requester_location': 'requester_location_name',
  'due_date'          : 'due_by'
};

// Mapping for table fields name to export fields
const EXPORT_FIELDS_NAME_ALIAS = {
  change: {
    ...PCR_FIELDS_NAME_ALIAS,
    'risk'              : 'risk_type',
    'change_type'       : 'change_type_name',
    'change_window'     : 'change_window_name',
    'change_reason'     : 'plan__change_reason',
    'change_impact'     : 'plan__change_impact',
    'change_plan'       : 'plan__change_plan',
    'backout_plan'      : 'plan__backout_plan',
    'status_approval'   : 'approval_status_name',
    'maintenance_window': 'change_window_name'
  },
  problem: {
    ...PCR_FIELDS_NAME_ALIAS
  },
  ticket: {
    'agent'             : 'responder_name',
    'status'            : 'status_name',
    'priority'          : 'priority_name',
    'source'            : 'source_name',
    'department'        : 'department_name',
    'group'             : 'group_name',
    'urgency'           : 'urgency_name',
    'impact'            : 'impact_name',
    'display_id'        : 'display_id',
    'assigned_to'       : 'responder_name',
    'created_at_date'   : 'created_at',
    'due_date'          : 'due_by',
    'closed_at_date'    : 'closed_at',
    'updated_at_date'   : 'updated_at',
    'ticket_subject'    : 'subject',
    'approval_status'   : 'approval_status_name',
    'workspace_id'		  : 'workspace_name',
    'created_by'        : 'created_by_name',
    'requester_location': 'requester_location_name',
  },
	release: {
		...PCR_FIELDS_NAME_ALIAS,
		'release_type'       : 'rel_type_name',
		'closed_at'					 : 'completed_at'
	}
};

const PCR_DEFAULT_SELECTED_FIELDS = {
  display_id      : true,
  status_name     : true,
  requester_info  : true,
  owner           : true,
  group_name      : true,
  department_name : true,
  priority_name   : true
};

const DEFAULT_SELECTED_FIELDS = {
  change: {
    ...PCR_DEFAULT_SELECTED_FIELDS
  },
  problem: {
    ...PCR_DEFAULT_SELECTED_FIELDS
  },
  ticket: {
    display_id      : true,
    status_name     : true,
    requester_info  : true
  },
	release: {
    ...PCR_DEFAULT_SELECTED_FIELDS,
		requester_info: false
  }
};

const MULTI_WORKSPACE_MODE_DEFAULT_SELECTED_FIELDS = {
  change: {
    workspace_name  : true
  },
  problem: {
    workspace_name  : true
  },
  ticket: {},
	release: {
    workspace_name  : true
  }
}

const EXPORT_MULTI_FIELD_MAPPING = {
  change: {
    'assigned_to'   : ['owner', 'group_name']
  },
  problem: {
    'assigned_to'   : ['owner', 'group_name']
  },
  ticket: {
    'requester'     : ['requester_name', 'requester_info'],
    'assigned_to'   : ['responder_name', 'group_name']
  },
	release: {
    'assigned_to'   : ['owner', 'group_name']
  },
};

// Removing extra fields from list table fields
const EXPORT_IGNORED_FIELDS = {
  change: [],
  problem: [],
	release: ['requester'],
  ticket: ['state', 'sla_status']
};

const EXPORT_FIELDS_LABEL_ALIAS = {
  change: {
    'agent'     : 'fs.tcpr_common.export_fields.agent_name'
  },
  problem: {
    'agent'     : 'fs.tcpr_common.export_fields.agent_name',
    'due_by'    : 'fs.common.export_fields.problem_fields.due_by_time'
  },
  ticket: {
    'agent'     : 'fs.common.export_fields.ticket_fields.agent'
  },
	release: {
    'agent'     : 'fs.tcpr_common.export_fields.agent_name',
		'closed_at' : 'fs.tcpr_common.export_fields.completed_time'
  },
};

const DEFAULT_EXPORT_OPTION = { export_format: 'csv'};

const PCR_COMMON_CONSTANT_FIELDS = [
  {
    name    : 'created_at',
    label   : 'fs.tcpr_common.export_fields.created_time'
  },
  {
    name    : 'closed_at',
    label   : 'fs.tcpr_common.export_fields.closed_time'
  },
  {
    name    : 'updated_at',
    label   : 'fs.tcpr_common.export_fields.updated_time'
  },
];

const EXPORT_CONSTANT_FIELDS = {
  change: [
    {
      name    : 'display_id',
      label   : 'fs.common.export_fields.change_fields.change_id'
    },
    ...PCR_COMMON_CONSTANT_FIELDS,
    {
      name    : 'approval_status_name',
      label   : 'fs.common.export_fields.change_fields.change_approval_status'
    }
  ],
  problem: [
    {
      name    : 'display_id',
      label   : 'fs.common.export_fields.problem_fields.problem_id'
    },
    ...PCR_COMMON_CONSTANT_FIELDS,
    {
      name    : 'analysis__problem_symptom',
      label   : 'fs.common.export_fields.problem_fields.analysis_problem_symptom'
    },
    {
      name    : 'analysis__problem_cause',
      label   : 'fs.common.export_fields.problem_fields.analysis_problem_cause'
    },
    {
      name    : 'analysis__problem_impact',
      label   : 'fs.common.export_fields.problem_fields.analysis_problem_impact'
    }
  ],
	release: [
    {
      name    : 'display_id',
      label   : 'fs.common.export_fields.release_fields.release_id'
    },
    ...PCR_COMMON_CONSTANT_FIELDS
  ],
  ticket: [
    {
      name    : 'display_id',
      label   : 'fs.common.export_fields.ticket_fields.ticket_id'
    },
    {
      name    : 'requester_name',
      label   : 'fs.common.export_fields.ticket_fields.requester_name'
    },
    {
      name    : 'requester_info',
      label   : 'fs.common.export_fields.ticket_fields.requester_email'
    },
    {
      name    : 'created_at',
      label   : 'fs.common.export_fields.ticket_fields.created_time'
    },
    {
      name    : 'due_by',
      label   : 'fs.common.export_fields.ticket_fields.due_by_time'
    },
    {
      name    : 'resolved_at',
      label   : 'fs.common.export_fields.ticket_fields.resolved_time'
    },
    {
      name    : 'closed_at',
      label   : 'fs.common.export_fields.ticket_fields.closed_time'
    },
    {
      name    : 'updated_at',
      label   : 'fs.common.export_fields.ticket_fields.updated_time'
    },
    {
      name    : 'first_response_time',
      label   : 'fs.common.export_fields.ticket_fields.initial_response_time'
    },
    {
      name    : 'time_tracked_hours',
      label   : 'fs.common.export_fields.ticket_fields.time_tracked'
    },
    {
      name    : 'first_res_time_bhrs',
      label   : 'fs.common.export_fields.ticket_fields.fr_time'
    },
    {
      name    : 'resolution_time_bhrs',
      label   : 'fs.common.export_fields.ticket_fields.resolution_time'
    },
    {
      name    : 'outbound_count',
      label   : 'fs.common.export_fields.ticket_fields.agent_interactions'
    },
    {
      name    : 'inbound_count',
      label   : 'fs.common.export_fields.ticket_fields.customer_interactions'
    },
    {
      name    : 'resolution_status',
      label   : 'fs.common.export_fields.ticket_fields.resolution_status'
    },
    {
      name    : 'first_response_status',
      label   : 'fs.common.export_fields.ticket_fields.first_response_status'
    },
    {
      name    : 'ticket_tags',
      label   : 'fs.common.export_fields.ticket_fields.tags'
    },
    {
      name    : 'ticket_survey_results',
      label   : 'fs.common.export_fields.ticket_fields.survey_result'
    },
    {
      name    : 'approval_status_name',
      label   : 'fs.common.export_fields.ticket_fields.approval_status'
    }
  ]
}

const ADV_FILTER_ENHANCEMENT_FIELDS_BY_MODULE = (intl, module, currentAccount) => {
  let additionalFields = [];
  switch(module) {
    case 'change': {
      additionalFields = changeAdvancedFiltersFields(intl, currentAccount);
      break;
    }
    default:
      break;
  }
  return additionalFields;
};

const changeAdvancedFiltersFields = (intl, currentAccount) => {
  let addnFields = [
    {
      name: 'requester_location_name',
      label: intl.t('fs.common.export_fields.ticket_fields.requester_location'),
      defaultField: true,
    },
    {
      name: 'requester_vip',
      label: intl.t('fs.common.export_fields.ticket_fields.requester_vip'),
      defaultField: true,
    }
  ]
  if(currentAccount.isChangeSlaPolicyEnabled) {
    addnFields = [...addnFields, DUE_BY_DATE(intl)];
  }
  return addnFields;
};

const DUE_BY_DATE = (intl) => {
  return {
    name: 'due_by',
    label: intl.t('fs.common.export_fields.ticket_fields.due_by_time'),
    defaultField: true,
  }
};

const TICKET_RESOLUTION_NOTES = (intl) => {
  return {
    name: 'resolution_notes_data',
    label: intl.t('fs.common.export_fields.ticket_fields.resolution_notes'),
    defaultField: true,
    exportLabel: intl.t('fs.common.export_fields.ticket_fields.resolution_notes')
  }
};

const SKILL = (intl) => {
  return {
    name: 'skill_name',
    label: intl.t('fs.common.export_fields.ticket_fields.skill'),
    defaultField: true,
    exportLabel: intl.t('fs.common.export_fields.ticket_fields.skill')
  }
};

const TICKET_ADV_FILTER_ENHANCEMENT_FIELDS = (intl) => {
  return [
    {
      name: 'association_type',
      label: intl.t('fs.common.association_type'),
      defaultField: true,
    },
    {
      name: 'requester_location_name',
      label: intl.t('fs.common.export_fields.ticket_fields.requester_location'),
      defaultField: true,
    },
    {
      name: 'requester_vip',
      label: intl.t('fs.common.export_fields.ticket_fields.requester_vip'),
      defaultField: true,
    }
  ]
};

const TICKET_ADV_FILTER_MSP_FIELDS = [
  {
    name: 'workspace_state',
    label: 'fs.common.export_fields.ticket_fields.client_status',
    defaultField: true,
  }
];

const SET_DATE_FIELDS = {
  fields: [
  {
    name: 'from',
    fieldOptions : { isFromDate : true },
    fields: []
  },
  {
    name: 'to',
    fieldOptions : { isFromDate : false },
    fields: []
  }
]};

const EXPORT_SET_DATE_FIELDS = {
  'start_date' : { id: 'start_date', name: 'exportStartDate', label: 'fs.common.start_date' },
  'end_date'   : { id: 'end_date', name: 'exportEndDate', label: 'fs.common.end_date' }
};

const CLIENT_EXPORT_OPTIONS = {
  'active'    : { id: 'active', label: 'fs.common.active_clients' },
  'all' : { id: 'all', label: 'fs.common.all_workspaces' },
  'specific' : { id: 'specific', label: 'fs.common.specific_clients' }
};

const EXPORT_CONTACT_FILTER_TYPE = [
  { id: 'active', label: 'fs.common.active_contacts' },
  { id: 'all', label: 'fs.common.all_contacts' }
];

export {
  STATUS_OPTIONS,
  RANGE_OPTIONS,
  EXPORT_FORMAT_TYPES,
  DEFAULT_EXPORT_OPTION,
  EXPORT_CONSTANT_FIELDS,
  EXPORT_EXCLUDED_FIELDS,
  EXPORT_FIELDS_NAME_ALIAS,
  EXPORT_FIELDS_LABEL_ALIAS,
  EXPORT_MULTI_FIELD_MAPPING,
  EXPORT_IGNORED_FIELDS,
  DEFAULT_SELECTED_FIELDS,
  MULTI_WORKSPACE_MODE_DEFAULT_SELECTED_FIELDS,
  SET_DATE_FIELDS,
  EXPORT_SET_DATE_FIELDS,
  TICKET_ADV_FILTER_ENHANCEMENT_FIELDS,
  TICKET_ADV_FILTER_MSP_FIELDS,
  TICKET_RESOLUTION_NOTES,
  ADV_FILTER_ENHANCEMENT_FIELDS_BY_MODULE,
  CLIENT_EXPORT_OPTIONS,
  EXPORT_CONTACT_FILTER_TYPE,
  SKILL
}
