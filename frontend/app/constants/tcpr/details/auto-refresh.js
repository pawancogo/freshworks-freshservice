const TASK_CREATE       = 'task_create';
const TASK_UPDATE       = 'task_update';
const PRIVATE_NOTE      = 'private_note';
const BROADCAST_NOTE    = 'broadcast_note';

const ATTRIBUTES_LIST = [
    // default fields
    ['status', 'status_name'],
    ['priority', 'priority_name'],
    ['impact', 'impact_name'],
    ['risk', 'risk_name'],
    ['group_id', 'group_name'],
    ['owner_id', 'owner_name'],
    ['department_id', 'department_name'],
    ['requester_id', 'requester_name'],
    ['workspace_id', 'workspace_name'],
    ['deleted','soft_delete']
];

const RTS_SUPPORTED_MODULES = ['change'];

const CONVERSATIONS_GROUP = [PRIVATE_NOTE, BROADCAST_NOTE];
// PCR
const DUPLICATE_ATTR_LIST = ['updated_at', 'group_workspace_id', 'flexifield_changes'];

// Terminate advanced auto refresh on workspace change
const AAR_STOP_ATTRS = {
    change: ['workspace_id', 'change_type']
};

// Attributes that control access
const AAR_ACCESS_CONTROL_ATTRS = {
    change: ['group_id', 'agent_id']
};

const AAR_STOP_MESSAGE = intl => ({
    change: {
        'workspace_id': intl.t('fs.tcpr_common.details.auto_refresh.aar_terminated', {field: intl.t('fs.common.workspace')}),
        'change_type': intl.t('fs.tcpr_common.details.auto_refresh.aar_terminated', {field: intl.t('fs.changes.details.change_type')}),
        'update_frequency': intl.t('fs.tcpr_common.details.auto_refresh.aar_terminated_frequent_updates')
    }
});

const AAR_REFLECT_DELAY = 3000;

const AAR_REFLECT_DELAY_TEST_ENV = 30;

const AAR_PROP_PANE_ATTRS = {
    change: [ 
        'priority', 'priority_name', 
        'status', 'status_name', 
        'summary_status', 'workspace_id',
        'approval_status',
        'impact', 'impact_name',
        'risk', 'risk_name',
        'category', 'sub_category', 'item_category', 
        'department_id', 'department_name', 
        'responder_id',
        'group_id', 'group_name',
        'change_type', 'change_type_name',
        'planned_effort', 'planned_start_date', 'planned_end_date', 
        'due_by', 'current_due_by', 
        'tags',
        'state_flow_id'
    ]
}

function generateConstantsForEntity(module) {
    const ENTITY_CONSTANTS = {
        ENTITY_UPDATE: `${module}_update`,
        ENTITY_ASSET: `${module}_asset`,
        ENTITY_APPROVAL: `${module}_approval`,
        ENTITY_ASSOCIATION: `${module}_assoc`
    }

    const BASE_CONSTANTS = {
        ...ENTITY_CONSTANTS,
        TASK_CREATE, 
        TASK_UPDATE,
        PRIVATE_NOTE,
        BROADCAST_NOTE,
        CONVERSATIONS_GROUP,
        PUBLIC: 'public',
        NOTE_CREATE: 'itil_note_create',
        NOTE_UPDATE: 'itil_note_update',
        UPDATES_GROUP: [`${module}_update`, TASK_UPDATE, `${module}_asset`, `${module}_assoc`, `${module}_approval`],
        WORKSPACE_CHANGE: 'workspace_change'
    }

    const BASE = {
        change: {
            ...BASE_CONSTANTS,
            // channel name where updates are sent
            ATTRIBUTES_LIST: [...ATTRIBUTES_LIST, ['change_type', 'change_type_name']],
            DUPLICATE_ATTR_LIST: [...DUPLICATE_ATTR_LIST, 'state_flow_id', 'state_traversal'],
            CHANNEL: {
                NAMESPACE: 'fs_change_update_',
                // we don't need channel join and channel left notifications in PCR auto refresh.
                OPT: 0
            }
        }
    }

    return BASE[module];
}

export {
    generateConstantsForEntity,
    RTS_SUPPORTED_MODULES,
    AAR_STOP_ATTRS,
    AAR_STOP_MESSAGE,
    AAR_REFLECT_DELAY,
    AAR_REFLECT_DELAY_TEST_ENV,
    AAR_PROP_PANE_ATTRS,
    AAR_ACCESS_CONTROL_ATTRS
}