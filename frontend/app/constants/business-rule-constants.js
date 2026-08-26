import { NEW_TICKET_FIELDS_MAP, TICKET_EXCLUDED_FIELDS } from './tickets/new-ticket';
import { NEW_TICKET_FILED_CONFIG } from './common/form-field-configs/new-entity/ticket';
import { WORKSPACE_STATES } from './workspace/common';
import { NEW_CHANGE_FIELDS_MAP } from './changes/new-change';
import { NEW_CHANGE_FIELD_CONFIG } from './common/form-field-configs/new-entity/change';
import { NEW_PROBLEM_FIELDS_MAP } from './problems/new-problem';
import { NEW_PROBLEM_FIELD_CONFIG } from './common/form-field-configs/new-entity/problem';

const MODULE_CONSTANTS_MAP = {
	ticket: {
		excludedFields: TICKET_EXCLUDED_FIELDS,
		defaultFieldMap: NEW_TICKET_FIELDS_MAP,
		fieldConfig: NEW_TICKET_FILED_CONFIG,
		subType: 'create-new-ticket',
		filterWorkspaceChoices: true,
		getWorkspaces: function () { // All workspaces except draft ones which user doesnt have manage_tickets permission
			let currentUserWorkspacesIds = this.currentUser.getPrivilegedWorkspaces('manage_tickets').map(ws => +(ws.id));
			let result = this.workspaces.allWorkspaces.reduce((acc, ws) => {
				if (ws.state === WORKSPACE_STATES.DRAFT && !currentUserWorkspacesIds.includes(+(ws.id))) {
					return acc;
				}
				acc.push(+(ws.id));
				return acc;
			}, []);
			return result;
		},
		supportedFieldsForMoveForm: ['workspace_id', 'group_id', 'responder_id'],
		dependencyMapping: {
			'workspace_id': ['group_id', 'responder_id'],
			'group_id': ['responder_id']
		} 
	}, 
	change: {
		defaultFieldMap: NEW_CHANGE_FIELDS_MAP,
		fieldConfig: NEW_CHANGE_FIELD_CONFIG,
		subType: 'create-new-change',
		filterWorkspaceChoices: true,
		getWorkspaces: function() {
			return this.currentUser.getPrivilegedWorkspaces('create_changes').map(ws => +(ws.id))
		},
		supportedFieldsForMoveForm: ['workspace_id', 'group_id', 'responder_id'],
		dependencyMapping: {
			'workspace_id': ['group_id', 'responder_id'],
			'group_id': ['responder_id']
		},
		payloadFieldMapping: { // The below fields are expected in different names in the payload
			'responder_id': 'owner_id'
		}
	},
	problem: {
		defaultFieldMap: NEW_PROBLEM_FIELDS_MAP,
		fieldConfig: (component) => NEW_PROBLEM_FIELD_CONFIG(component.moment, component.currentAccount),
		subType: 'create-new-problem',
		filterWorkspaceChoices: true,
		getWorkspaces: function() {
			return this.currentUser.getPrivilegedWorkspaces('create_problems').map(ws => +(ws.id))
		},
		supportedFieldsForMoveForm: ['workspace_id', 'group_id', 'responder_id'],
		dependencyMapping: {
			'workspace_id': ['group_id', 'responder_id'],
			'group_id': ['responder_id']
		},
		payloadFieldMapping: {
			'responder_id': 'owner_id'
		}
	}
}



export {
	MODULE_CONSTANTS_MAP
}