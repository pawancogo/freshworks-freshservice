import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	name() {
		return faker.random.word();
	},
	description() {
		return faker.lorem.sentence();
	},
	workspace_id() {
		return faker.random.number({ min: 8, max: 9 }).toString();
	},
	active() {
		return false
	},
	trigger_type() {
		return faker.random.number({ min: 1, max: 2 });
	},
	survey_id: "1",
	withQuickAssign: trait({
		afterCreate(surveyTrigger) {
			surveyTrigger.update(surveyTrigger.active);
		}
	}),
	withEventData: trait({
		event: {
			"name": "status",
			"from": 2,
			"to": 3
		},
		channels: [
			{
				"id": "SC_01",
				"type": "EMAIL"
			}
		],
		audience: ["requester"]
	}),
	withAdditionalData: trait({
		event: {
			"name": "status",
			"from": 2,
			"to": 3
		},
		condition_data: {
			"any": [
				{
					"name": "subject",
					"operator": "is",
					"value": "desc"
				}
			]
		},
		channels: [
			{
				"id": "SC_01",
				"type": "EMAIL"
			}
		],
		audience: ["requester"]
	}),
	withScheduleAdditionalData: trait({
		event: "custom",
		condition_data: {
			"any": [
				{
					"name": "department_ids",
					"operator": "includes",
					"value": [{ id: 9085, value: "Customer Support" }]
				}
			]
		},
		channels: [
			{
				"id": "SC_01",
				"type": "EMAIL"
			}
		],
		audience: "requesters",
		schedule: {
			day_list: "THURSDAY",
			ends_after: "19",
			frequency: "months",
			interval: "9",
			schedule_time: "01:00",
			start_date: "2024-09-29T18:30:00.000Z",
			week_occurrence: "4"
		}
	}),
	withAdditionalSettingsData: trait({
		survey_link_expiry_in_days: 365,
		reminder_days: [2, 3, 4],
		regulate: { count: 100, expiry: 350 }
	}),
	withStaledAdditionalData: trait({
		event: {
			"name": "status",
			"from": 2,
			"to": 3
		},
		condition_data: {
			"any": [
				{
					"name": "mouli_subject",
					"operator": "is",
					"value": "desc"
				},
				{
					"name": "priority",
					"operator": "is",
					"value": "desc"
				}
			]
		},
		channels: [
			{
				"id": "SC_01",
				"type": "EMAIL"
			}
		],
		audience: ["requester"]
	}),
	withEmailEmbed: trait({
		event: {
			"name": "agent_manually"
		},
		channels: [
			{
				"id": "SC_01",
				"type": "EMAIL_EMBED"
			}
		],
		audience: ["requester"]
	}),
	withMulitpleCollectors: trait({
		event: {
			"name": "status",
			"from": 2,
			"to": 3
		},
		channels: [
			{
				"id": "SC_01",
				"type": "EMAIL"
			},
			{
				"id": "SC_02",
				"type": "TEAMS"
			}
		],
		audience: ["requester"]
	}),
	withClientConfiguration: trait({
		event: {
			"name": "status",
			"from": 2,
			"to": 3
		},
		condition_data: {
			"any": [
				{
					"name": "subject",
					"operator": "is",
					"value": "desc"
				},
				{
					"name": "workspace_id",
					"operator": "includes",
					"value": [
						{
						'id' : 9085,
						'name' : "America"
						}
					]
				}
			]
		},
		channels: [
			{
				"id": "SC_01",
				"type": "EMAIL"
			}
		],
		audience: ["requester"]
	}),

});
