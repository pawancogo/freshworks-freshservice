import { TEMPLATE_TYPES } from 'freshservice/constants/workspace/common';
import agentsGroups from 'freshservice/mirage/fixtures/agents_groups';
import { deepCloneNestedObject } from 'freshservice/utils/common';

const TASK_WS_FIELD = {
	"id": "183eea653f4d081693dee2888942d6776289",
	"name": "workspace_id",
	"default": true,
	"position": 3,
	"deleted": false,
	"required": false,
	"visible": true,
	"label": "Workspace",
	"placeholder": "Workspace",
	"type": 1003,
	"fields": [],
	"field_options": {
		"required_for_create": "true",
		"required_for_closure": "true"
	},
	"dom_type": "dropdown",
	"column_name": null,
	"choices": [],
	"choices_hash": {}
}

async function mockAgentsGroupsData() {
	this.server.get('/api/_/bootstrap/agents_groups', () => {
		let {agents, groups} = deepCloneNestedObject(agentsGroups);
		this.transformAgentGroup?.(agents, groups);
		return { agents, groups };
	});

	this.server.loadFixtures('agents_groups');

	this.set('agentsGroups', this.owner.lookup("service:agentsGroups"));

	await this.agentsGroups.taskInstance;
}

function addAgentsAndGroupsIntoWs(agents, groups, agentIndex, groupIndex, workspaceValue) {
	groups[groupIndex].workspace_id = workspaceValue, agents[agentIndex].workspace_ids = [workspaceValue];
	groups[groupIndex].agent_ids = [agents[agentIndex].id]
	agents[agentIndex].group_ids = agents[agentIndex].member_of = [groups[groupIndex].id];
}

function wsAccountSetup(server, store) {
	server.create('workspace', 'asPrimaryWs', 'asNonDeletable', {agents: agentsGroups['agents']});
	server.create('workspace', 'asGlobalWs', 'asNonDeletable', {agents: agentsGroups['agents']});
	server.createList('workspace', 7, 'withActiveState', {agents: agentsGroups['agents']});
	server.createList('workspace', 2, 'withArchivedState', {agents: agentsGroups['agents']});
	server.create('workspace', { agents: agentsGroups['agents'], template_type: TEMPLATE_TYPES.it });
	server.create('workspace', { agents: agentsGroups['agents'], template_type: TEMPLATE_TYPES.hr });

	store.pushPayload({'workspaces': server.db.workspaces});

	return {
		temp_features: [],
		isSingleWsMode: false,
		isMultiWorkspaceMode: true,
		workspaces: server.db.workspaces
	}
}

export {
	TASK_WS_FIELD,
	mockAgentsGroupsData,
	addAgentsAndGroupsIntoWs,
	wsAccountSetup
}
