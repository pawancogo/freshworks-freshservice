import { Factory } from 'miragejs';
import faker from 'faker';

export default Factory.extend({
	google() {
		return faker.random.boolean();
	},
	password() {
		return faker.random.boolean();
	},
	magiclink() {
		return faker.random.boolean();
	},
	sso() {
		return faker.random.boolean();
	},
});
