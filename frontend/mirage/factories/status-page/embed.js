import { Factory } from 'ember-cli-mirage';
import faker from 'faker';
import moment from 'moment';

import AgentsGroups from 'freshservice/mirage/fixtures/agents_groups';

export default Factory.extend({
	name() {
		return faker.random.word();
	},

	createdAt() {
		return moment().subtract(10, 'days').toISOString();
	},

	updatedAt(){
		return moment(this.createdAt).add(5, 'days').toISOString();
	},

	afterCreate(statusEmbed) {
		if (!statusEmbed.updatedBy) {
			statusEmbed.update({
				updatedBy: AgentsGroups.agents[0].id
			})
		}
	},
});
