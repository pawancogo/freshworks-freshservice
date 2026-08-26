import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},

	name() {
		return `${faker.name.firstName()} ${faker.name.lastName()}`;
	},

	email() {
		let [firstName, lastName] = this.name.toLowerCase().split(' ');
		return faker.internet.exampleEmail(firstName, lastName);
	}
});
