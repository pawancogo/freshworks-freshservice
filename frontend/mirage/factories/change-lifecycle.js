import faker from 'faker';

import { Factory, trait } from 'ember-cli-mirage';

export default Factory.extend({
	id(i) {
		return ++i;
	},
	condition_data() {
		return { name: 'change_type', value: 1, operator: 'is' };
	},
	description() {
		return faker.lorem.sentences();
	},
	name(name) {
		if (name) return name;
		return faker.lorem.words();
	},

	state_list() {
		return Array.from({ length: 15 }, (_, i) => ({ id: i+1, value: faker.random.word() }));
	},

	// only for internal purpose
	state_list_length() {},

	withCustomConditionData: trait({
		condition_data() {
			return {
				name: 'change_type',
				value: this.change_type || 1,
				operator: 'is'
			}
		}
	}),

	withStateList: trait({
		afterCreate(lifecycle) {
			let state_list = Array.from({ length: lifecycle.state_list_length }, (_, i) => ({ id: i+1, value: faker.lorem.sentences() }));
			lifecycle.update({ state_list });
		}
	}),

	state_properties() {
		return { field_lock_config: {} };
	},

	withStateProperties: trait({
		afterCreate(lifecycle) {
			lifecycle.update({ state_properties: lifecycle.state_properties });
		}
	}),

	workspace_id: null,

	status() {
		return faker.random.arrayElement([1, 2]);
	},
	parent_id() {
		return faker.random.number();
	},
	transitions() {
		return {};
	},

	withTransitions: trait({
		afterCreate(lifecycle) {
			lifecycle.update({ transitions: lifecycle.transitions })
		}
	}),

	last_updated_user() {
		return {};
	},
	created_at() {
		return faker.date.recent();
	},
	updated_at() {
		return faker.date.recent();
	},
	updated_at_token() {
		return faker.random.number();
	}
});