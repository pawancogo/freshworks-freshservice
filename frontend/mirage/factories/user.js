import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

// (model's actual attrs are underscore-cased)
export default Factory.extend({
	id(i) {
		return ++i;
	},
	first_name() {
		return faker.name.firstName();
	},
	last_name() {
		return faker.name.lastName();
	},
  email() {
		return faker.internet.exampleEmail(this.first_name?.toLowerCase(), this.last_name?.toLowerCase());
	},
	name() { // Gets extended from models/user.js in the actual models/agent.js
		return `${this.first_name || ''} ${this.last_name || ''}`;
	},
	fullName() {
		return this.name || `${this.first_name || ''} ${this.last_name || ''}`;
	},
	primary_email() { return this.email; },

	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	time_zone() {
		return faker.random.arrayElement(['chennai', 'london', 'paris']);
	},
	time_format() {
		return faker.random.arrayElement(['12h', '24h']);
	},
	language() {
		return faker.random.arrayElement(['en', 'ar', 'ca']);
	},
	deleted() {
		return false;
	},
	// tba other attrs
  withPhoneNumbers: trait({
    afterCreate(user) {
			if(!user.phone && !user.mobile) {
				const phone = faker.phone.phoneNumber('+91 ##### #####');
				const mobile = faker.phone.phoneNumber('+91 ##### #####');
				user.update({
					mobile,
					phone
				});
			}
    }
  }),
	withForgottenUser: trait({
		forgotten: true,
		deleted: true,
		name: 'Forgotten User'
	})
});
