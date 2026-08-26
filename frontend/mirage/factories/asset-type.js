import { Factory, trait } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({
	id(i) {
		return ++i;
	},
	name() {
		return faker.random.word();
	},
	label() {
		return faker.random.word();
	},
	value() {
		if ( this.id === 1 ) {
			return 'requester_id';
		}
		return faker.random.word();
	},
	parent_asset_type_id() {
		return +this.id === 1 ? null : this.id - 1;
	},
	asset_type_ref_id: null,
	cloud: trait({
		asset_type_ref_id: 110000000000000
	}),
	service: trait({
		asset_type_ref_id: 105000000000000
	}),
	visible: true
});
