import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

// (model's actual attrs are underscore-cased and simple getters & traits are camel-cased)
export default Factory.extend({
	id(i) {
		return ++i;
	},
	email() {
		return `ana.parker${this.id}@gmail.com`;
	},
    created_at() {
		return faker.date.past().toISOString();
	},
    updated_at() {
		return faker.date.past().toISOString();
	},
	verified() {
		return !!(+(this.id) % 2);
	},
	channels() {
		return [1];
	},
	timezone() {
		return faker.random.arrayElement(['chennai', 'london', 'paris']);
	},
	
});