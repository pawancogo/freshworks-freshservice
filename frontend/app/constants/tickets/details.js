import { INCIDENT_ID_PREFIX } from "../app-constants";
import { WIDGET_ID_BY_NAME, TIME_ENTRY, POST_INCIDENT_REPORT } from "../widgets-sidebar/tickets/details";
import FieldState from 'freshservice/Class/field-state';

const DEFAULT_TAB = [
    { "name" : "details" }
]

const COMPONENTS_PATH = "module-tickets/details/";

const FREDDY_COMPONENTS_PATH = "freddy-suggestion/"

const RELATED_TICKETS_COMPONENTS_PATH = "related-tickets/";

const ORPHAN_TICKET = {
	id: "orphan_ticket",
	hierarchy: 0
}

const CHILD_TICKET = {
	id: "child_ticket",
	hierarchy: 1
}

const PARENT_TICKET = {
	id: "parent_ticket",
	hierarchy: 2
}

const INCIDENT  = "Incident";
const ALERT = "Alert";
const MAJOR_INCIDENT = "Major Incident"

const RELATED_TICKETS = "related_tickets";
const TASKS = "tasks";
const APPROVALS = "approvals";
const RESOLUTION_NOTES_TAB = "resolution_notes";

const RESOLUTION_NOTES_FIELD = (intl) => {
	return {
		id: 'resolution_notes_data',
		custom: false,
		defaultField: true,
		name: 'resolution_notes_data',
		fieldName: 'resolution_notes_data',
		title: intl.t('fs.tickets.resolution_summary.resolution_notes'),
		stateType: 'resolution-notes',
		modelPropertyPath: "resolutionNotes",
		fieldState: new FieldState(),
		editable: true
	}
}

// Note: If new tab is added in ticket details in future, we must include Interactivity beacon in that tab component
const TICKET_DETAILS_TABS = [
    ['details',           'module-tickets/details/details-tab-content'],
    ['related_tickets',   'module-tickets/details/related-tickets'],
    ['tasks',             'ui-components/common-module/tabs/tasks'],
    ['approvals',         'ui-components/common-module/tabs/approvals'],
    ['assets',            'ui-components/common-module/tabs/assets'],
    ['inventory_and_services','ui-components/common-module/tabs/ci-services'],
    ['alerts',            'module-tickets/details/tabs/alerts'],
    ['associations',      'ui-components/common-module/tabs/associations'],
    ['responders',        'module-tickets/details/tabs/responders'],
    ['activity',        'ui-components/common-module/tabs/activities'],
    ['impacted_services', 'ui-components/common-module/tabs/impacted-services'],
    ['resolution_notes',    'module-tickets/details/resolution-summary'],
    ['empty',           null]
];

// { "details": "module-tickets/details/details-tab-content" }
const TICKET_DETAILS_TAB_COMPONENTS = TICKET_DETAILS_TABS.reduce((acc, arr) => {
    acc[arr[0]] = arr[1];
    return acc;
}, {});


const TICKET_FREDDY_SUGGESTIONS_TAB_COMPONENTS = {
    "solution_articles" : `${COMPONENTS_PATH}${FREDDY_COMPONENTS_PATH}solution-articles`,
    "canned_responses" : `${COMPONENTS_PATH}${FREDDY_COMPONENTS_PATH}canned-responses`,
    "similar_incidents" : `${COMPONENTS_PATH}${FREDDY_COMPONENTS_PATH}similar-incidents`
}
const RELATED_TICKETS_TAB_COMPONENTS = {
	"child_ticket" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}child-tickets`,
	"parent_ticket" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}child-tickets`,
	"child_ticket_archived" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}child-tickets`,
	"parent_ticket_archived" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}child-tickets`,
	"predecessor_tickets" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}eob-tickets`,
	"predecessor_tickets_archived" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}eob-tickets`,
	"successor_tickets" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}eob-tickets`,
	"successor_tickets_archived" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}eob-tickets`
}
const LINKED_TICKETS_TAB_COMPONENTS = {
	"linked_tickets" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}linked-associations/linked-child-tickets`,
	"linked_problem" : `${COMPONENTS_PATH}${RELATED_TICKETS_COMPONENTS_PATH}linked-associations/linked-problem`,
}

const TOOLTIP_DELAY = 300;
const TEXT_FIELDS_MAX_LENGTH = 255;

const DETAIL_PAGE_FROALA_EDITOR_IDS = {
  "APPROVAL": "details-approval-form-froala-editor",
  "TASK": "details-task-form-froala-editor",
}

const INTEGRATED_RESOURCE_PROPERTIES = {
    status: "status_name",
    priority: "priority_name",
    due_by: "due_by",
    responder_id: "responder_id",
    group_id: "group_name",
    source: "source_name"
}

const CLOSURE_RULE_AND_TAB = {
    check_child_tickets_closed_or_resolved: RELATED_TICKETS,
    check_ticket_incompleted_tasks: TASKS,
    check_ticket_resolution: RESOLUTION_NOTES_TAB
};

const CLOSURE_RULE_AND_WIDGET = {
    check_ticket_time_tracker: WIDGET_ID_BY_NAME[TIME_ENTRY],
    check_post_incident_report_is_published: WIDGET_ID_BY_NAME[POST_INCIDENT_REPORT]
};

const CLOSURE_RULE_CONFIGS = {
    closed: {
        status: 'closed',
        options: ['check_child_tickets_closed', 'check_child_tickets_closed_or_resolved']
    },
    resolved: {
        status: 'resolved',
        options: ['check_child_tickets_closed_or_resolved']
    }
}

const SIMILAR_TICKETS_TABS = {
    unresolved: 'unresolved',
    resolved: 'resolved'
};

const similarTicketActions = () => {
	const actions = [
		{
			name: 'add_as_child',
			disable: false
		},
        {
			name: 'add_as_parent_ticket',
			disable: false
		},
		{
			name: 'reassign',
			disable: false
		},
		{
			name: 'associate_problem',
			disable: false
		},
		{
			name: 'merge',
			disable: false
		}
	];
	return actions
}

// Confirmation modal actions below.
const DELETE_TICKET = 'delete';
const DELETE_ARCHIVED_TICKET = 'archive_delete';
const DELETE_PARENT_TICKET = 'parent_delete';
const SPAM_TICKET = 'spam';
const CLOSE_TICKET = 'close';
const DELETE_STATUS_INCIDENT_TICKET = 'status_incident_delete';
const SPAM_STATUS_INCIDENT_TICKET = 'status_incident_spam';
const SPAM_WITH_STATUS_INCIDENT_TICKET = 'spam_with_status_incident';
const SPAM_SR_WITH_CHILD_INCIDENTS = 'spam_sr_with_child_incidents';
const DELETE_SR_WITH_CHILD_INCIDENTS = 'delete_sr_with_child_incidents';

const CONFIRMATION_MODAL_CONFIGS = {
    delete: {
        title: "fs.tickets.details.quick_actions.delete_ticket_title",
        submitText: "fs.common.delete",
        submitButtonClass: "btn-danger",
        content: "fs.tickets.details.quick_actions.delete_ticket"
    },
    status_incident_delete: {
        title: "fs.tickets.details.quick_actions.delete_ticket_title",
        submitText: "fs.common.proceed",
        submitButtonClass: "btn-danger",
        content: "fs.tickets.details.quick_actions.delete_status_incident"
    },
    status_incident_spam: {
        title: "fs.tickets.details.quick_actions.spam_ticket",
        submitText: "fs.common.proceed",
        submitButtonClass: "btn-danger",
        content: "fs.tickets.details.quick_actions.delete_status_incident_spam"
    },
    archive_delete: {
        title: "fs.tickets.details.quick_actions.delete_ticket_title",
        submitText: "fs.form.button.delete_permanently",
        submitButtonClass: "btn-danger",
        content: "fs.tickets.details.quick_actions.delete_archived_ticket"
    },
    parent_delete: {
        title: "fs.tickets.details.quick_actions.delete_parent_ticket_title",
        submitText: "fs.common.delete",
        submitButtonClass: "btn-danger",
        content: "fs.tickets.details.quick_actions.parent_delete"
    },
    parent_sr_with_req_items: {
        key: "parent_sr_with_req_items",
        title: "fs.tickets.details.quick_actions.sr_to_inc_title",
        submitText: "fs.common.confirm",
        content: "fs.tickets.details.quick_actions.sr_to_inc_type_change"
    },
    sr_with_req_items: {
        key: "sr_with_req_items",
        title: "fs.tickets.details.quick_actions.sr_to_inc_title",
        submitText: "fs.common.confirm",
        content: "fs.tickets.details.quick_actions.sr_to_inc_type_change_1"
    },
    parent_sr_with_req_items_alert: {
        key: "parent_sr_with_req_items_alert",
        title: "fs.tickets.details.quick_actions.sr_to_alert_title",
        submitText: "fs.common.confirm",
        content: "fs.tickets.details.quick_actions.sr_to_alert_type_change"
    },
    sr_with_req_items_alert: {
        key: "sr_with_req_items_alert",
        title: "fs.tickets.details.quick_actions.sr_to_alert_title",
        submitText: "fs.common.confirm",
        content: "fs.tickets.details.quick_actions.sr_to_alert_type_change_1"
    },
    minor_or_major_ticket: {
        key: "minor_or_major_ticket",
        title: "fs.tickets.details.quick_actions.inc_to_sr_title",
        submitText: "fs.common.confirm",
        content: "fs.tickets.details.quick_actions.inc_to_sr_type_change"
    },
    spam: {
        key: "spam",
        title: "fs.tickets.details.quick_actions.spam_parent_ticket_title",
        submitText: "fs.common.confirm",
        content: "fs.tickets.details.quick_actions.parent_spam"
    },
    spam_with_status_incident:{
        key: "spam",
        title: "fs.tickets.details.quick_actions.spam_parent_ticket_title",
        submitText: "fs.common.confirm",
        submitButtonClass: "btn-danger",
        content: "fs.tickets.details.quick_actions.parent_spam_with_status_incident"
    },
    close: {
        key: "close",
        title: "fs.tickets.details.quick_actions.close_parent_ticket_title",
        submitText: "fs.common.confirm",
        content: "fs.tickets.details.quick_actions.parent_close"
    },
		[SPAM_SR_WITH_CHILD_INCIDENTS]: {
				key: "spam",
				title: "fs.tickets.details.quick_actions.spam_sr_with_child_inc_title",
				submitText: "fs.tickets.mark_as_spam",
				content: "fs.tickets.details.quick_actions.parent_sr_spam_with_child_incident",
				checkbox: {
					title: 'fs.tickets.details.quick_actions.exclude_incident_child_tickets',
				}
		},
		[DELETE_SR_WITH_CHILD_INCIDENTS]: {
				key: "delete",
				title: "fs.tickets.details.quick_actions.delete_sr_with_child_inc_title",
				submitText: "fs.common.delete",
				submitButtonClass: "btn-danger",
				content: "fs.tickets.details.quick_actions.parent_sr_delete_with_child_incident",
				checkbox: {
					title: 'fs.tickets.details.quick_actions.exclude_incident_child_tickets',
				}
		}
};

const RELATED_TICKETS_RADIO_OPTIONS = [{ 'id': 'new_ticket', 'value': true, label: 'fs.tickets.child_tickets.new_ticket' }, { 'id': 'existing_ticket', 'value': false, label: 'fs.tickets.child_tickets.existing_ticket' }]

const DESC_CONTAINER_CLASS = 'ticket-details-description-container';


const RESPONSIVE_TAB_NAV_CONFIG = {
    tab_text_font: '600 14px -apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif',
    tab_pill_font: '400 12px -apple-system, BlinkMacSystemFont, "Segoe UI", "Roboto", "Helvetica Neue", Arial, sans-serif',
    offset: 18,
    tab_padding_width: 32,
    tab_pill_width: 24,
    more_tab_width: 84
}

const FREDDY_SIMILAR_SUGGESTIONS_CONFIG = {
    ticket: {
        icon: 'color-ticket',
        description: 'fs.freddy_suggestions.tickets.desc',
        linkText: 'fs.freddy_suggestions.tickets.link_text',
        fetchId: 'similarIncidents',
        fetchContent: 'similarIncidentsInfo',
        fetchIdPayload: 'similar_ticket_suggestions',
        queryParams: 'related_tickets',
				associatedKey: 'assocChangeCausesIds',
        canShow: function() {
            return this.currentAccount.isSimilarIncidentSuggesterEnabled && this.currentUser.hasScopedAbilities(['similar_incident_suggester'], this.ticketModel);
        },
        getIds: (suggestions) => {
            return [...suggestions.resolved, ...suggestions.unresolved];
        }
    },
    change: {
        icon: 'color-change',
        description: 'fs.freddy_suggestions.changes.desc',
        linkText: 'fs.freddy_suggestions.changes.link_text',
        fetchId: 'similarChanges',
        fetchContent: 'similarChangesInfo',
        fetchIdPayload: 'initiating_changes',
        fetchContentPayload: 'changes',
        queryParams: 'associations',
        canShow: function () {
          const isIncidentOrMajorIncident =
            this.ticketModel.isIncident || this.ticketModel.isMajorIncident;
          return (
            isIncidentOrMajorIncident &&
            this.currentAccount.hasFreddyConfig(
              'initiating_change_suggester_enabled'
            ) &&
            this.currentUser.hasScopedAbilities(
              ['initiating_change_suggester'],
              this.ticketModel
            )
          );
        },
        getIds: (suggestions) => {
            return suggestions.closed;
        }
    }
}

const MOVE_WS_FORM_FIELDS = ['group_id','responder_id'];

const COPILOT_SDK_CONFIG = {
	debug: false,
	useCaseId: 'ticket-details-copilot-slider',
	displayMode: 'ambient',
};

export {
	DEFAULT_TAB,
	APPROVALS,
	CHILD_TICKET, PARENT_TICKET, ORPHAN_TICKET,
	TICKET_DETAILS_TAB_COMPONENTS,
    INTEGRATED_RESOURCE_PROPERTIES,
    INCIDENT,
    MAJOR_INCIDENT,
    INCIDENT_ID_PREFIX,
    TICKET_FREDDY_SUGGESTIONS_TAB_COMPONENTS,
    RELATED_TICKETS_TAB_COMPONENTS,
    ALERT,
    TOOLTIP_DELAY,
    DETAIL_PAGE_FROALA_EDITOR_IDS,
    CLOSURE_RULE_AND_TAB,
    CLOSURE_RULE_AND_WIDGET,
    CLOSURE_RULE_CONFIGS,
    CONFIRMATION_MODAL_CONFIGS,
    DELETE_TICKET, DELETE_ARCHIVED_TICKET, DELETE_PARENT_TICKET, SPAM_TICKET, CLOSE_TICKET, DELETE_STATUS_INCIDENT_TICKET, SPAM_STATUS_INCIDENT_TICKET, SPAM_WITH_STATUS_INCIDENT_TICKET,
    SPAM_SR_WITH_CHILD_INCIDENTS,
    DELETE_SR_WITH_CHILD_INCIDENTS,
    TEXT_FIELDS_MAX_LENGTH,
    DESC_CONTAINER_CLASS,
    RESPONSIVE_TAB_NAV_CONFIG,
    RELATED_TICKETS_RADIO_OPTIONS,
    SIMILAR_TICKETS_TABS,
    similarTicketActions,
    RESOLUTION_NOTES_TAB,
    RESOLUTION_NOTES_FIELD,
    LINKED_TICKETS_TAB_COMPONENTS,
    FREDDY_SIMILAR_SUGGESTIONS_CONFIG,
    MOVE_WS_FORM_FIELDS,
    COPILOT_SDK_CONFIG
}
