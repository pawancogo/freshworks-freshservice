import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';
import agents_groups from '../fixtures/agents_groups';

export default Factory.extend({
	name() {
		return faker.random.word();
	},
	description() {
		return faker.lorem.sentence();
	},
	agent_group_id() {
		return 7; //Database Team
	},
	status() {
		return 'ACTIVE';
	},
	invalid_numbers_present() {
		return true;	
	},
	afterCreate(schedule) {
		const agentGroup = agents_groups.groups.find(group => group.id === schedule.agent_group_id);
		schedule.update({agent_group_name: agentGroup.name});
	},
	withShifts: trait({
		afterCreate(schedule, server) {
			schedule.update({ shifts: server.createList('shift', 15) });
		},
	}),
});
