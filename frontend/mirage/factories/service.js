import { Factory, trait } from "ember-cli-mirage";
import faker from "faker";

export default Factory.extend({
	id(i) {
		return ++i;
	},

	name() {
		return faker.random.word();
	},

	display_id() {
		return this.id;
	},

	impact() {
		return  faker.random.arrayElement(['low', 'medium', 'high']);
	},

	created_at() {
		return faker.date.past().toISOString();
	},

	updated_at() {
		return faker.date.recent().toISOString();
	},

	withTypeFields: trait({
		type_fields: {
			health_11: faker.random.arrayElement(['operational', 'needs_attention']),
			count_11: faker.random.number(),
			untitled_11: faker.date.future().toISOString(),
			maxreached_11: faker.random.boolean(),
			category_11: null
		}
	})
});
