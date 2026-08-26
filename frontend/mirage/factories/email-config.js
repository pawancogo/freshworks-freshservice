import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
		name() {
				return faker.name.firstName();
		},
		replyEmail() {
				return faker.internet.email();
		},
		toEmail() {
				return faker.internet.email();
		},
		active() {
				return true;
		},
		primaryRole() {
				return false;
		},
		createdAt() {
				return faker.date.past();
		},
		updatedAt() {
				return faker.date.recent();
		},
		workspaceId() {
				return faker.random.number();
		},
});


