import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},

	name(i) {
		return `Config Set ${++i}`;
	},

	description(){
		return faker.lorem.sentence(10);
	},

	created_at() {
		return faker.date.past().toISOString();
	},

	updated_at() {
		return faker.date.past().toISOString();
	},

	target_account_id: 3,
	updated_by: 6,
	operation_type: 'export_set',

	status: 'not_initiated',

	withCompletedState: trait({
		status: 'completed'
	}),

	withWorkspace: trait({
		target_workspace_id: 11,
		target_workspace() {
			return {
				"name": "Finance Admin"
			}
		}
	}),
	target_account_name(i) {
		return `Account ${++i}`;
	}
});
