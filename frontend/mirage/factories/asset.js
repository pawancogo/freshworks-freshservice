import { Factory, trait } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({
	id(i) {
		return i;
	},
	displayId(i) {
		return i;
	},
	name() {
		return faker.random.word();
	},
	label() {
		return faker.random.word();
	},
	location() {
		return faker.random.word();
	},
	ciTypeID() {
		// max limit is relative to the number of asset types, refer default.js
		return faker.random.number({ min: 0, max: 50 })
	},
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	assetType() {
		return faker.random.word();
	},
	userName() {
		return faker.name.findName();
	},
	is_cloud_action_supported: true,
	//traits
	withServiceAssetType: trait({
		ciTypeID: 11
	})
});
