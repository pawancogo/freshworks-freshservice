import { Factory } from "ember-cli-mirage";

export default Factory.extend({
	id(i) {
		return i;
	},
	fulfilled_request(value) {
		return value || false;
	},
	requested_item_id(value) {
		return value || null;
	},
	quantity(value) {
		return value || null
	},
	ticket_id(id) {
		return id || null
	},
	asset_type(type) {
		return type || null;
	}
});