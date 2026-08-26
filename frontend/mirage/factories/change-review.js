import { Factory } from 'ember-cli-mirage';

import faker from "faker";

export default Factory.extend({
	id(i) {
		return ++i;
	},
	description() {
		return faker.lorem.sentence();
	},
	description_text() {
		return this.description;
	},
	attachments() {
		return [];
	},
	change_id: null
});