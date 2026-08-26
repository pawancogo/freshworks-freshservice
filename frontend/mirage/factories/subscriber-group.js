import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},
	name() {
		return `${faker.company.bsNoun()} Group`;
	},
	type() {
		return 2; // REQUESTER_GROUP
	},
	status() {
		return 1; // active
	},
	verified() {
		return true;
	},
	verification_required() {
		return false;
	},
	subscribe_all_services() {
		return false;
	},
	service_ids() {
		return [];
	},
	external_reference() {
		return null;
	},
});
