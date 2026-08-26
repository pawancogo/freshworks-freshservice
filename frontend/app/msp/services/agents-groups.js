import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
import AgentsGroups from 'freshservice/services/agents-groups';

export default class MSPagentsGroups extends AgentsGroups {

	getGroupObjectsByWorkspace() {
		return this.groups;
	}

	getMappedAllGroupsByWorkspace() {
		let groups = this.groups.map(group => ({
			id: group.id,
			value: group.name
		}));
		
		return groups;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	getMappedAgentsByGroup(groupId) {
		let groupAgents = this.rawAgentGroups.get(groupId);
		return groupAgents.map(groupAgent => {
			return {
				id: groupAgent.id,
				value: groupAgent.name,
				workspaceIds: groupAgent.workspaceIds,
				email: groupAgent.email,
				isAgentDeleted: groupAgent.deleted
			}
		});
	}
}