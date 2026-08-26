import { Factory } from 'ember-cli-mirage';

import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},
	body() {
		return faker.lorem.sentence();
	},
	body_text() {
		return faker.lorem.sentence();
	},
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	notify_emails() {
		return [faker.internet.email()];
	}
});