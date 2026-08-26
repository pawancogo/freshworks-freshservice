const CHANNEL_EVENTS = {
    join : 'CHANNEL_JOIN',
    left : 'LEFT_CHANNEL'
};

// Ticket Details Notifications
const TASK_CREATE               = 'task_create';
const TASK_UPDATE               = 'task_update';
const TICKET_UPDATE             = 'ticket_update';
const TICKET_ASSET              = 'ticket_asset';
const TICKET_ASSOCIATION        = 'ticket_assoc';
const TICKET_APPROVAL           = 'ticket_approval';
const TICKET_CHILD_ASSOCIATION  = 'ticket_childassoc';
const AGENT_REPLY       = 'agent_reply';
const PRIVATE_NOTE      = 'private_note';
const CUSTOMER_REPLY    = 'customer_reply';
const BROADCAST_NOTE    = 'broadcast_note';
const NOTE_CREATE       = 'note_create';
const NOTE_UPDATE       = 'note_update';
const PUBLIC            = 'public';
const ALERT_UPDATE      = 'alert_update';
const ALERT_DESTROY     = 'alert_destroy';
const WORKSPACE_CHANGE  = 'workspace_change';
const CONVERSATIONS_GROUP   = [ AGENT_REPLY, PRIVATE_NOTE, CUSTOMER_REPLY, BROADCAST_NOTE ];
const UPDATES_GROUP         = [ TICKET_UPDATE, TASK_UPDATE, TICKET_ASSET, TICKET_ASSOCIATION, TICKET_APPROVAL, TICKET_CHILD_ASSOCIATION ];
const ZOOM_MEETING_STATUS = 'zoom_meeting_status';

// Ticket Attributes
const DUPLICATE_ATTR_LIST = [ 'updated_at', 'frDueBy', 'restore', 'custom_fields', 'flexifield_changes'];
const ATTRIBUTES_LIST = [['priority', 'priority_name'], ['status', 'status_name'],
                ['urgency', 'urgency_name'], ['source', 'source_name'],
                ['ticket_type', 'type_name'], ['impact', 'impact_name'],
                ['group_id', 'group_name'],  ['agent_id' ,'agent_name'],
                ['responder_id', 'responder_name'], ['department_id', 'department_name'],
                ['category', 'category_name'], ['sub_category', 'sub_category_name'],
                ['item_category', 'item_category_name'], ['tags', 'tags_added'],
                ['tags','tags_removed'], ['spam','mark_spam'], ['deleted','soft_delete'] ];

// All relevant attributes/fields for advanced auto refresh
const AAR_PROP_PANE_ATTRS = [
    'priority', 'priority_name', 
    'status', 'summary_status', 'status_name', 
    'source', 'source_name', 
    'urgency', 'urgency_name', 
    'impact', 'impact_name', 
    'category', 'sub_category', 'item_category', 
    'department_id', 'department_name', 
    'responder_id', 'responder_name', 
    'sla_status', 
    'group_id', 
    'workspace_id',
    'agent',
    'ticket_type',
    'planned_effort', 'planned_start_date', 'planned_end_date', 
    'due_by', 'fr_due_by', 
    'tags'
];

// All non field model attributes affected through prop pane field change
const AAR_PROP_PANE_NON_FIELD_ATTRS = [
    'priority_name', 
    'status_name', 
    'source_name', 
    'urgency_name', 
    'impact_name', 
    'department_name', 
    'responder_name',
    'due_by',
    'fr_due_by'
];

// Terminate advanced auto refresh on ticket type and workspace change
const AAR_STOP_ATTRS = ['workspace_id', 'ticket_type'];

// Attributes that control access
const AAR_ACCESS_CONTROL_ATTRS = ['group_id', 'responder_id'];

const AAR_STOP_MESSAGES = intl => ({
    'ticket_type': intl.t('fs.tcpr_common.details.auto_refresh.aar_terminated', {field: intl.t('fs.tickets.details.ticket_type')}),
    'workspace_id': intl.t('fs.tcpr_common.details.auto_refresh.aar_terminated', {field: intl.t('fs.common.workspace')}),
    'update_frequency': intl.t('fs.tcpr_common.details.auto_refresh.aar_terminated_frequent_updates')
});

const AAR_REFLECT_DELAY = 3000;

const AAR_REFLECT_DELAY_TEST_ENV = 30;

export {
    TICKET_UPDATE,
    CHANNEL_EVENTS, PUBLIC,
    TASK_CREATE, TASK_UPDATE,
    NOTE_CREATE, NOTE_UPDATE,
    AGENT_REPLY, PRIVATE_NOTE,
    ALERT_UPDATE, ALERT_DESTROY,
    TICKET_ASSET, TICKET_APPROVAL,
    CUSTOMER_REPLY, BROADCAST_NOTE,
    CONVERSATIONS_GROUP, UPDATES_GROUP,
    TICKET_ASSOCIATION, TICKET_CHILD_ASSOCIATION,
    AAR_PROP_PANE_ATTRS,
    AAR_STOP_ATTRS,
    AAR_STOP_MESSAGES,
    AAR_ACCESS_CONTROL_ATTRS,
    AAR_REFLECT_DELAY,
    AAR_REFLECT_DELAY_TEST_ENV,
    AAR_PROP_PANE_NON_FIELD_ATTRS,
    DUPLICATE_ATTR_LIST, ATTRIBUTES_LIST, WORKSPACE_CHANGE,
    ZOOM_MEETING_STATUS
}
