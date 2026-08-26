import { TIME_ENTRIES } from './time-entries';

const dependentAlert = {
	id: 'view_alerts',
	level: ['tickets', 'alerts-children.0'],
	name: 'privileges.view_alerts',
	alert: 'ticket_alerts_confirm_txt'
};

const FREDDY_GRANDFATHERING_PERMISSIONS = [
	{
		dom_type: "check_box",
		id: "ticket_field_suggester"
	},
	{
		dom_type: "check_box",
		id: "similar_incident_suggester"
	}
];

const TICKET = {
	id: 'tickets',
	children: [{
		dom_type: 'check_box',
		id: 'manage_tickets',
		dependent_childs: [ dependentAlert ],
		class: 'nested',
		children: [{
				dom_type: 'check_box',
				id: 'reply_ticket'
			},
			{
				dom_type: 'check_box',
				id: 'forward_ticket'
			},
			{
				dom_type: 'check_box',
				id: 'edit_note_choice',
				privilege: '0',
				class: 'nested',
				children: [{
						dom_type: 'radio_button',
						id: 'edit_note'
					},
					{
						dom_type: 'radio_button',
						id: 'edit_note_own',
						class: 'default_on_select'
					}
				]
			},
			{
				dom_type: 'check_box',
				id: 'edit_conversation'
			},
			{
				dom_type: 'check_box',
				id: 'delete_meeting',
				exclude_for_cloud_types: ["ESM"]
			},
			{
				dom_type: 'check_box',
				id: 'merge_or_split_ticket'
			},
			{
				dom_type: 'check_box',
				id: 'edit_ticket_properties',
				dependent_childs: [ dependentAlert ],
				class: 'nested'
			},
			{
				dom_type: 'check_box',
				id: 'move_tickets',
				validate: ({ currentAccount }) => { // additional validation beyond temp_feature, and feature checks
					if (!currentAccount.hasMoreThanOneWorkspace || currentAccount.hasFeature('msp_plugin')) {
						return false;
					}
					return true;
				}
			},
			{
				dom_type: 'check_box',
				id: 'manage_ticket_tasks'
			},
			TIME_ENTRIES.children[0],
			{
				dom_type: 'check_box',
				id: 'csat_response_view'
			},
			{
				dom_type: 'check_box',
				id: 'delete_ticket'
			},
			{
				dom_type: 'check_box',
				id: 'export_tickets'
			},
			{
				dom_type: 'check_box',
				id: 'manage_status_page_incidents',
				feature: 'status_page',
				class: 'nested',
				has_hidden: true,
				children: [{
					dom_type: 'hidden',
					id: 'delete_status_page_incidents',
					feature: 'status_page'
				}]
			},
			{
				dom_type: 'check_box',
				id: 'review_post_incident_report',
			},
		]
	}],
	conditionalPermissions: (permission, account) => {
		// Time entry privileges are moved under Time entries module for MSP accounts
		if (account.msp) {
			let timeEntryIndex = permission.children[0].children.findIndex(child => child.id === 'view_time_entries');
			if (timeEntryIndex > -1) {
				permission.children[0].children.splice(timeEntryIndex, 1);
			}
		}
		if (account.hasFeature('oncall_scheduling')) {
			permission.children[0].children.push({
				dom_type: 'check_box',
				id: 'notify_oncall_responders'
			});
		}
		if (account.hasFeature('major_incident')) {
			permission.children[0].children.push({
				dom_type: 'check_box',
				id: 'mi_create',
				class: 'nested',
				has_hidden: true,
				children: [
					{
						dom_type: 'hidden',
						id: 'mi_promote'
					},
					{
						dom_type: 'check_box',
						id: 'mi_demote'
					}
				]
			},
			{
					dom_type: 'check_box',
					id: 'create_post_incident_report',
					class: 'nested',
					has_hidden: true,
					children: [{
						dom_type: 'hidden',
						id: 'manage_post_incident_report'
					}]
			}
			);
		}
		if (account.hasFreddyMigrationEnterpriseAddon) {
			permission.children.push(...FREDDY_GRANDFATHERING_PERMISSIONS);
		}

		let editTask = permission.children[0].children[8];
		editTask.class = 'nested';
		editTask.children = [{
			dom_type: 'check_box',
			id: 'reorder_ticket_tasks'
		},
		{
			dom_type: 'check_box',
			id: 'edit_ticket_tasks_dependency'
		}];


		if (!account.hasOrIsOldSandboxAccount) {
			if (!account.hasTempFeature('esm_doc_list_view')) {
				permission.children[0].children.push({
					dom_type: 'check_box',
					id: 'generate_view_docs',
					children: [{
						dom_type: 'check_box',
						id: 'generate_view_restricted_docs'
					}]
				});
			} else {
				permission.children[0].children.push({
					dom_type: 'check_box',
					id: 'view_requested_document',
					children: [{
						dom_type: 'check_box',
						id: 'generate_requested_document'
					},
					{
						dom_type: 'check_box',
						id: 'delete_requested_document'
					},
					{
						dom_type: 'check_box',
						id: 'view_requested_document_restricted',
						children: [{
							dom_type: 'check_box',
							id: 'generate_requested_document_restricted'
						},
						{
							dom_type: 'check_box',
							id: 'delete_requested_document_restricted'
						}]
					}]
				});
			}
		}

		if (account.hasTempFeature('parallel_approvals')) {
			permission.children[0].children.find(item => item.id == 'edit_ticket_properties').children = [{
				dom_type: 'check_box',
				id: 'edit_ticket_approval_groups',
				children: [{
					dom_type: 'check_box',
					id: 'cancel_ticket_approvals',
					label: 'cancel_ticket_approval_groups'
				}]
			},
			{
				dom_type: 'check_box',
				id: 'edit_ticket_approval_chains'
			}];
		}
		else {
			permission.children[0].children.find(item => item.id == 'edit_ticket_properties').children = [{
				dom_type: 'check_box',
				id: 'cancel_ticket_approvals'
			}];
		}
		if (account.hasFeature('status_page')) {
			const statusPagePermission = permission.children[0].children.find(
				(child) =>
					child.id === 'manage_status_page_incidents'
			);
			statusPagePermission.class = 'nested';
			statusPagePermission.has_hidden = false;
			statusPagePermission.label = 'upsert_status_page_incidents';
			statusPagePermission.children[0].dom_type = 'check_box';
		}
	}
};

export {
	TICKET
}
