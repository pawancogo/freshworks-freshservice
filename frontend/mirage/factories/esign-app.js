import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return `${i + 1}`;
	},
	name() {
		return `${faker.company.bsBuzz()} - ${faker.hacker.noun()}`;
	},
	esign_provider_name() {
		return faker.company.companyName();
	},
	description() {
		return faker.lorem.sentence();
	},
	icon_url() {
		return faker.image.imageUrl(100, 100, 'business', true);
	},
	installed_app_id(i) {
		return `${1000000 + i}`;
	},
	esign_enabled() {
		return faker.datatype.boolean();
	},
	app_enabled() {
		return faker.datatype.boolean();
	},
	show_upgrade() {
		return faker.datatype.boolean();
	}
});
