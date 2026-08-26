import { Factory } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	name() {
		return faker.random.word();
	},
	status() {
		return 'ACTIVE';
	},
	rank(i) {
		return ++i;
	},
	escalation_policy_paths() {
		return [
			{
				channels: [7],
				id: faker.random.number(),
				level: 1,
				notify_interval: 0,
				position: 1,
				escalation_policy_path_notifiers: [
					{
						notifier: null,
						notifier_type: 0,
						roster_type: 0,
					},
				],
			},
			{
				channels: [1],
				id: faker.random.number(),
				level: 2,
				notify_interval: 120,
				position: 1,
				escalation_policy_path_notifiers: [
					{
						notifier: null,
						notifier_type: 0,
						roster_type: 0,
					},
				],
			},
		];
	},
	conditions() {
		return [
			{
				module: 'ticket',
				operator: 2,
				property: 'priority',
				value: ['2'],
			},
			{
				module: 'ticket',
				operator: 0,
				property: 'category',
				value: ['Legal Review - Customer Documents'],
			},
			{
				module: 'ticket',
				operator: 0,
				property: 'sub_category',
				value: 'NDA',
			},
		];
	},
	condition_type() {
		return 1;
	},
	repeat_count() {
		return 2;
	},
	stakeholders() {
		return {};
	},
	shift_ids() {
		return [-1];
	},
});
