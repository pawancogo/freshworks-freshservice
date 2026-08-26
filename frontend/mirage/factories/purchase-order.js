import { Factory } from 'ember-cli-mirage';

import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},
	name() {
		return `Purchase Order for ${faker.lorem.sentence()}`;
	},
	po_number() {
		return `PO-${this.id}`
	},
	status() {
		return 20;
	},
	status_name() {
		return 'Open';
	}
});