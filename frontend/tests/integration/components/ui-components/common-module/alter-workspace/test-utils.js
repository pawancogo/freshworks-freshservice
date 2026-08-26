import allTypesOfFields from 'freshservice/mirage/fixtures/ticket-form-fields';
import { workspaceField } from 'freshservice/mirage/fixtures/ticket-form-fields';

export const CONFIG = {
	ticket: {
		"module": "ticket",
		"moduleCapitalized": "Ticket",
		"modulePlural": "tickets",
		"modulePluralCapitalized": "Tickets",

	},
	change: {
		"module": "change",
		"moduleCapitalized": "Change",
		"modulePlural": "changes",
		"modulePluralCapitalized": "Changes",
	},
	problem: {
		"module": "problem",
		"moduleCapitalized": "Problem",
		"modulePlural": "problems",
		"modulePluralCapitalized": "Problems",
	}
};

export const prepareEntityData = async function (moduleType = 'ticket') {
	this.server.get(`/api/_/${moduleType}_form_fields`, () => ({
		[`${moduleType}_fields`]: allTypesOfFields.concat([workspaceField])
	}));
	this.server.get('/api/_/business_rules', () => ({ business_rules: [] }));

	this.store = this.owner.lookup('service:store');
	this.store.pushPayload({
		workspaces: [
			{ id: 1, display_id: 1, agent_ids: [1], name: 'Global', state: 'active'}, 
			{ id: 2, display_id: 2, agent_ids: [1], name: 'IT', state: 'active'},
			{ id: 3, display_id: 3, agent_ids: [1], name: 'Legal', state: 'draft'},
			{ id: 4, display_id: 4, agent_ids: [1], name: 'Games', state: 'draft'}
		]
	});

	const moduleFields = this.owner.lookup('service:module-fields');
	await moduleFields.fetchModuleFields.perform(moduleType);

	const record = this.store.createRecord(moduleType, { displayId: '1', workspace_id: 1 });
	this.setProperties({
		config: CONFIG[moduleType],
		model: record,
		currentEntity: record,
		onSubmit: () => {},
		isBulk: false
	});
};
