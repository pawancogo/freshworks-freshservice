import { DEFAULT_CATEGORY } from 'freshservice/constants/tickets/new-ticket';
import { excludeBusinessAgents } from 'freshservice/utils/workspace';

/**
 * @description
 * This method will return the agent choices
 * @param {Service} agentsGroups - agentsGroups Service
 * @param {Service} intl - intl Service
 * @param {Service} currentUser - currentUser Service
*/
const fetchAgents = ({ agentsGroups, restrictBusinessAgents }, workspaceId) => {
	if(workspaceId){
		return agentsGroups.getMappedAllAgentsByWorkspace(+workspaceId);
	}

	let activeAgents = agentsGroups.agents.filterBy('deleted', false);
	let validAgents = restrictBusinessAgents ? excludeBusinessAgents(activeAgents) : activeAgents;
	let mappedAgents = validAgents.map((agent) => ({ id: agent.id, value: agent.displayName }));

	return mappedAgents;
};

/**
 * @description
 * This method will return the group choices
 * @param {Service} agentsGroups - agentsGroups Service
 * @param {Number} workspaceId - workspace ID
 * @param {String} optionValuePath - property name for the value (default: 'value')
*/
const fetchGroups = ({agentsGroups}, workspaceId, optionValuePath = 'value') => {
	if(workspaceId){
		return agentsGroups.getMappedAllGroupsByWorkspace(+workspaceId, optionValuePath);
	}
	return agentsGroups.groups
				.toArray()
				.map((group) => ({ id: group.id, [optionValuePath]: group.name }));
}

/**
 * @description
 * This method will update the field config based up on parameters passed
 * Update the properties which are common to all pages
 * Page will specific properties can be handled in page specific form callback
 * @param {Object} options - field config options object
 * @param {String} fieldType - type of the field
 * @param {Service} intl - intl Service
 * @param {Service} currentUser - currentUser Service
 * @param {Service} agentsGroups - agentsGroups Service
*/
const UPDATE_COMMON_FIELD_CONFIG_PROPS = (options, fieldType, agentsGroups) => {
	switch (true) {
		case (fieldType === 'default_agent'):
			options.getChoices = fetchAgents({ agentsGroups, restrictBusinessAgents: options.restrictBusinessAgents }, options.workspaceId);
			break;

		case (fieldType === 'default_group'):
			options.getChoices = fetchGroups({ agentsGroups }, options.workspaceId);
			break;

		case fieldType.includes('custom') && !fieldType.includes('lookup'):
			options.optionLabelPath = 'label';
			options.optionValuePath = 'value';
			break;

		case ['default_ticket_type', 'nested_field', DEFAULT_CATEGORY].includes(fieldType):
			options.optionValuePath = 'value';
			break;
	}

	return options;
}

const REQUESTER_SEARCH_URL = '/search/autocomplete/requesters';
const AGENT_SEARCH_URL = '/search/autocomplete/itil_agents';

const recalculateAgentsByGroup = ({agentsGroups, intl, restrictBusinessAgents, module}, groupValue, optionValuePath = 'value', skipAddingEmptyChoice = false, filterByWorkspaceId = false) => {
	const isAgentValid = (agent) =>  restrictBusinessAgents ? !agent.businessAgent : true;

	let agentsList;
	if (groupValue) {
		agentsList = agentsGroups.agents.filter(agent => !agent.deleted && agent.memberOf?.includes(groupValue) && isAgentValid(agent))
		.map(agent => ({ id: agent.id, [optionValuePath]: agent.displayName }));
	} else {
		if(filterByWorkspaceId) {
			agentsList = agentsGroups.getMappedAllAgentsByWorkspace(+filterByWorkspaceId, true, true, true, module, false, false, optionValuePath)
			.filter(agent => !agent.deleted && isAgentValid(agent));
		} else {
			agentsList = agentsGroups.agents
			.filter(agent => !agent.deleted && isAgentValid(agent))
			.map((agent) => ({ id: agent.id, [optionValuePath]: agent.displayName }));
		}
	}

	if (!agentsList.length && !skipAddingEmptyChoice) {
		agentsList = [{
			id: null,
			[optionValuePath]: intl.t("fs.common.no_agent_in_group"),
			disabled: true
		}]
	}

	return agentsList;
}

// Return requester search autocomplete url for module with certain flags
const requesterFieldSearchUrl = (field) => field.populateUsers ? REQUESTER_SEARCH_URL : AGENT_SEARCH_URL;

// Returns agent - even if deleted
const getAssignedAgent = ({agentsGroups}, responderValue, optionValuePath = 'value') => {
	let agent = agentsGroups.agents
		.filter(agent => agent.id === `${responderValue}`)?.[0];
	return { id: agent.id, [optionValuePath]: agent.displayName };
}

export {
	UPDATE_COMMON_FIELD_CONFIG_PROPS,
	REQUESTER_SEARCH_URL,
	AGENT_SEARCH_URL,
	recalculateAgentsByGroup,
	fetchAgents,
	fetchGroups,
	requesterFieldSearchUrl,
	getAssignedAgent
}
