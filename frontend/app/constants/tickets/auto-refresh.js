import { ADV_FILTER_DEFAULT_FIELDS } from 'freshservice/constants/advanced-view-query-form';
import { TICKET_STATUS_KEY_BY_VALUE as DEFAULT_STATUSES} from "freshservice/constants/ticket";

const SECRET_GROUP_FEATURE = 'secret_groups'; // pragma: allowlist secret

const ALL_UNRESOLVED_STATUS = [ DEFAULT_STATUSES.OPEN.toString(), DEFAULT_STATUSES.PENDING.toString()];

const NO_FILTER_VIEWS = ['deleted', 'spam', 'monitored_by'];

const TICKET_NOTIFICATION_TYPES = { 
    ticketCreated   : 'ticket_created',  
    ticketUpdated   : ['ticket_update', 
                        'note_create',
                        'note_update', 
                        'task_update',
                        'task_create']
};

const FIELD_TYPES = { 
    custom          : 'custom_field', 
    default         : 'default' 
};

const AGENT_SCOPES = { 
    groupTickets    : 'group_tickets', 
    allTickets      : 'all_tickets', 
    assignedTickets : 'assigned_tickets',
    aclGroupTickets : 'spec_group_tickets' 
};

const TICKET_CHANNELS = { 
    groupScope              : 'fs_ticket_listview_group',
    globalGroupScope        : 'fs_ticket_listview_groups', 
    globalScope             : 'fs_ticket_listview_global', 
    restrictedScope         : 'fs_ticket_listview_agent',
    ticketRefreshScope      : 'fs_ticket_update_',
    workspaceScope          : 'fs_ticket_listview_workspace',
    globalWorkspaceScope    : 'fs_ticket_listview_workspaces', 
    ticketViewScope         : `/{fullDomain}/collision/{ticketDisplayId}/view`,
    ticketViewPushScope     : `/{fullDomain}/collision/{ticketDisplayId}/view.notify`,
    ticketReplyScope        : `/{fullDomain}/collision/{ticketDisplayId}/reply`,
    ticketReplyPushScope    : `/{fullDomain}/collision/{ticketDisplayId}/reply.notify`,
    requestedItemScope      : 'fs_ticket_requested_item_',
};

const DEFAULT_DD_FIELDS = [ 'sub_category', 'item_category', 'association_type'];
const DEFAULT_NESTED_FIELDS = ['category'];
const TICKET_ASSOCIATION_SECTIONS = ['requester', 'service_item', 'associated_assets', 'impacted_services'];
const ASSOCIATION_TYPE_FIELDS = TICKET_ASSOCIATION_SECTIONS.flatMap(section => ADV_FILTER_DEFAULT_FIELDS[section])
const AGENT_FIELDS_IN_ASSOCIATION_SEC = ['associated_asset_managed_bys', 'impacted_services_managed_bys']
const GROUP_FIELDS_IN_ASSOCIATION_SEC = ['associated_asset_managed_by_groups', 'impacted_services_managed_by_groups']
const ASSOCIATION_CHECK_BOX_FIELDS = ['requester_vip'];
const FIELDS_TO_MAP_TO_STRING = ['group_id', 'responder_id', 'status', 'priority', 'source', 'impact', 'urgency', 'requester_id', 'department_id', 'created_by', ...ASSOCIATION_TYPE_FIELDS.filter(field => field !== 'requester_vip')];

export { 
    TICKET_NOTIFICATION_TYPES,
    FIELD_TYPES,
    AGENT_SCOPES,
    TICKET_CHANNELS,
    NO_FILTER_VIEWS,
    SECRET_GROUP_FEATURE,
    ALL_UNRESOLVED_STATUS,
    DEFAULT_DD_FIELDS,
    DEFAULT_NESTED_FIELDS,
    ASSOCIATION_TYPE_FIELDS,
    AGENT_FIELDS_IN_ASSOCIATION_SEC,
    GROUP_FIELDS_IN_ASSOCIATION_SEC,
    ASSOCIATION_CHECK_BOX_FIELDS,
    FIELDS_TO_MAP_TO_STRING
}
