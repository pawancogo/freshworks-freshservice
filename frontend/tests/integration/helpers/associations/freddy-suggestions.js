import changes from 'freshservice/mirage/constants/freddy-suggestions/changes';
import {
	generateAssociationsConfig as ticketAssociations,
	generateAssociationsPermissions as ticketAssociationPermissions,
} from 'freshservice/constants/tickets/associations';

async function getInitiatedChangesData(ticketAttributes = {}) {
	let intl = this.owner.lookup('service:intl');
	let moment = this.owner.lookup('service:moment');
	let currentUser = this.owner.lookup('service:current-user');
	let currentAccount = this.owner.lookup('service:current-account');
	let projectService = this.owner.lookup('service:project');
	let store = this.owner.lookup('service:store');

	await store.findAll('workspace');
	let workspace = store.peekRecord('workspace', 8);
	let ticketMirageModel = this.server.create('ticket', {
		id: 22,
		workspace_id: workspace.id,
		assoc_change_causes_ids: [1],
		...ticketAttributes,
	});
	const parentModel = await store.findRecord('ticket', ticketMirageModel.id);
	const changeIds = changes[parentModel.id].initiating_changes.closed;
	changeIds.forEach((id) => this.server.create('change', { id }));

	const associationConfig = ticketAssociations({
		intl,
		parentModel,
		permissions: ticketAssociationPermissions({
			parentModel,
			currentAccount,
			currentUser,
			projectService,
		}),
		moment,
		currentUser,
		currentAccount,
		projectService,
	});

	return {
		parentModel,
		associationConfig,
	};
}

export { getInitiatedChangesData };
