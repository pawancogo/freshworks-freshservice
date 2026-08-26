import { ADV_FILTER_DEFAULT_FIELDS } from 'freshservice/constants/advanced-view-query-form';

const NO_FILTER_VIEWS = ['deleted', 'monitored_by'];

const ASSOCIATION_EVENTS = ['itil_note_create', 'itil_note_update', 'itil_note_delete', 'task_create', 'task_update'];
const ASSOCIATION_IN_CHANGE_UPDATE_EVENT = ['assets', 'services', 'attached', 'freshrelease_properties'];

const CHANGE_NOTIFICATION_TYPES = { 
    changeCreated       : 'change_create',  
    changeUpdated       : ['change_update'], // keeping it in array if in future any other events are supported for RTS
    associationEvents   : ASSOCIATION_EVENTS
};

const FIELD_TYPES = { 
    custom          : 'custom_field', 
    default         : 'default' 
};

const CHANGE_CHANNELS = { 
    groupScope              : 'fs_change_list_group',
    globalScope             : 'fs_change_list_global', 
    workspaceScope          : 'fs_change_list_ws',
    userScope               : 'fs_change_list_user',
};

const DATE_TYPE_FIELD_NAMES = [
    'planned_end_date',
    'planned_start_date' 
];


/* 
    Nested field format 
    in basic filter : [{condition: 'category', operator: 'is', value: 'hardware'}, {condition: 'sub_category', operator: 'is', value: 'computer'}, {condition: 'item_category', operator: 'is', value: 'mouse'}]
    in adv filter : [{condition: 'category', operator: 'is', value: 'hardware', nested_fields: [{condition: 'sub_category', operator: 'is', value: 'computer'}, {condition: 'item_category', operator: 'is', value: 'mouse'}]]

    In basic filter, we can treat all level nested field as any other dropdown in the array of conditions
    In Adv filter, we need to treat parent level field with separate logic that would check for nested level fields satisfaction

*/
const DEFAULT_PARENT_NESTED_DD_FIELDS = ['category'];
const DEFAULT_DD_FIELDS = ['sub_category', 'item_category', 'change_window_id'];

const CHANGE_ASSOCIATION_SECTIONS = ['requester', 'associated_assets', 'services'];
const ASSOCIATION_TYPE_FIELDS = CHANGE_ASSOCIATION_SECTIONS.flatMap(section => ADV_FILTER_DEFAULT_FIELDS[section]);
const FIELDS_TO_MAP_TO_STRING = ['group_id', 'agent_id', 'status', 'priority', 'impact', 'risk', 'change_type', 'approval_status', 'department_id', 'change_window_id', ...ASSOCIATION_TYPE_FIELDS.filter(field => field !== 'requester_vip')];
const ASSOCIATION_CHECK_BOX_FIELDS = ['requester_vip'];
const AGENT_FIELDS_IN_ASSOCIATION_SEC = ['associated_asset_managed_bys', 'services_managed_bys'];
const GROUP_FIELDS_IN_ASSOCIATION_SEC = ['associated_asset_managed_by_groups', 'services_managed_by_groups'];  

export { 
    CHANGE_NOTIFICATION_TYPES,
    FIELD_TYPES,
    CHANGE_CHANNELS,
    NO_FILTER_VIEWS,
    DATE_TYPE_FIELD_NAMES,
    DEFAULT_DD_FIELDS,
    DEFAULT_PARENT_NESTED_DD_FIELDS,
    FIELDS_TO_MAP_TO_STRING,
    ASSOCIATION_IN_CHANGE_UPDATE_EVENT,
    ASSOCIATION_TYPE_FIELDS,
    ASSOCIATION_CHECK_BOX_FIELDS,
    AGENT_FIELDS_IN_ASSOCIATION_SEC,
    GROUP_FIELDS_IN_ASSOCIATION_SEC
}
