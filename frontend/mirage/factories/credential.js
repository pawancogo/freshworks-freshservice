import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({

	id(i) {
		return ++i;
	},

	credential_data(i) {
		return {
			app_name: faker.random.word(),
			grant_type: ++i,
			req_type: ++i,
			personal_access_token: faker.random.alphaNumeric(16),
		};
	},

	credential_type_id() {
		return faker.random.number({ min: 0, max: 999 });
	},

	name() {
		return faker.random.word();
	},

	credential_type_value() {
		const names = [
			'Personal Access Token'
		];
		return faker.random.arrayElement(names);
	}
})
