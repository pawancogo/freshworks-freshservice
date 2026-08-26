import { COMMON_FIELD_TYPES_MAP } from 'freshservice/constants/tcpr/details/common';

const MODULE_CONFIG = {
	module: "ticket",
	moduleCapitalized: "Ticket",
	modulePlural: "tickets",
	modulePluralCapitalized: "Tickets",
	moduleHasKanbanBoard: true, //Indictaes whether kanban is developed for the module

	viewIdKey: "view",

	apiViewIdKey: "filter",

	defaultView: "new_and_my_open",

	moduleViewModel: "ticket-filter",

	viewRoute: "tickets.view.show",
	viewIndexRoute: "tickets.view.index",

	// key used to store data in localStorage
	queryHashKey: "ticketsListQueryHash",

	advancedQueryHashKey: "ticketsListAdvancedQueryHash",

	selectedViewIdKey: "ticketsListSelectedView",

	showPageUrl: `/a/tickets/%@`,

	filterUnSupportedViews: ["spam", "deleted", "can_respond_to", "ticket_shared_with_me"],

	archivedView: 'archived_tickets',

	restrictedFilterViews: ['archived_tickets'],

	// Below default fields along with custom fields will not be available in restricted views
	skippedFieldsForRestrictedViews: [
		'default_due_by',
		'default_fr_due_by',
		'default_status',
		'default_urgency',
		'default_impact',
		'default_source',
		'default_planned_start_date',
		'default_planned_end_date',
		'default_planned_effort',
		'default_department',
		'default_requester',
		'default_tags',
		'default_category',
		'default_ticket_type',
		'default_created_by',
		'default_status_page_incident'
	],

	readOnlyViews: ['archived_tickets'],

	API: {
		exportFieldsURL: "tickets/export",
		bulk_update: "bulk_ticket_actions/update_multiple",
		canMerge: "merge_tickets/merge",
		confirmMerge: "merge_tickets/complete_merge",
		singleMoveWs: "tickets/:id/move_workspace",
		moveWorkspace: "tickets/move_workspace",
		canned_responses_folders: 'canned_response_folders',
		canned_responses: 'canned_responses'
	},
	columnCustomizer: {
		// skipHeaders removes the headers from being shown in UI, the removed headers will be mapped
		// to the sorted position of the value assigned to the key
		// ex => position of display_id will be same as ticket_subject when saving the columns
		skipHeaders: { display_id: 'ticket_subject' }
	},
	workspacePrivilege: 'manage_tickets',
	noQueryParamsInUrl: true,
	queryParams: ['per_page', 'page', 'order_by', 'order_type', 'query_hash','advanced_query_hash', 'default_query'],
	// link-to query params are sticky
	linkParams: { per_page: undefined, page: undefined, order_by: undefined, order_type: undefined, query_hash: undefined, advanced_query_hash: undefined, default_query: undefined },
	allowRenderLikeSIC: false,

};

const TICKET_FIELDS_MAP = {
	...COMMON_FIELD_TYPES_MAP,
  default_ticket_type: 'checkbox-group',
  default_tags: 'auto-complete',
  default_due_by: 'checkbox-group',
  custom_decimal: 'number-field'
};

const EMPTY_STATE_CONFIG = {
	module: 'tickets',
	module_key: 'ticket',
	title: 'fs.tickets.empty_state.title',
	desc: 'fs.tickets.empty_state.desc',
	img: '/a/assets/images/module-tickets/empty-state.svg',
	cta: {
		type: 'cards',
		cards: [
			{
				title: 'fs.tickets.empty_state.cta.ticket_form.title',
				desc: 'fs.tickets.empty_state.cta.ticket_form.desc',
				url: 'tickets.new',
				icon: 'create',
				isEmberRoute: true
			},
		],
	},
};

const SERVICE_CATALOG_CONFIG = {
	title: 'fs.tickets.empty_state.cta.support_portal.title',
	desc: 'fs.tickets.empty_state.cta.support_portal.desc',
	url: 'catalog.request-items',
	icon: 'service-portal',
	isEmberRoute: true
};

const EMPTY_STATE_EMAIL_CONFIG = {
	title: 'fs.tickets.empty_state.cta.helpdesk_email.title',
	desc: 'fs.tickets.empty_state.cta.helpdesk_email.desc',
	url: '/admin/email_configs/new',
	icon: 'mail-box',
}

export { MODULE_CONFIG, TICKET_FIELDS_MAP, EMPTY_STATE_CONFIG, EMPTY_STATE_EMAIL_CONFIG, SERVICE_CATALOG_CONFIG };
