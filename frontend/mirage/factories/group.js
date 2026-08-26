import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},
	name: faker.lorem.word(),
	withCustomNameTrait: trait({
		name() {
			return this.customName || faker.lorem.word()
		}
	}),
	auto_ticket_assign: false,
	ocs_schedule_id: null,
	workspace_id: 1,
	agent_ids: null,
	agent_count: trait({
		afterCreate(group, server) {
			// Allow the agent_count to be specified when creating the record
			const count = group.attrs.agent_count ?? faker.random.number({ min: 1, max: 5 }); // Default to a random number between 1 and 5 if not specified
			// Set agent_count as an attribute of the group
			group.update({ agent_count: count });
			const agentsIds = []
			// Create the specified number of agents and associate them with the group
			for (let i = 0; i < count; i++) {
				const agent = server.create('agent', {
					groupId: group.id, group_ids: [group.id],
					isAgentDeleted: group.attrs.deleted_agents > 0 && i < group.attrs.deleted_agents
				 });
				agentsIds.push(agent.id);
			}
			group.update({ agent_ids: agentsIds });
		}
	}),
});
