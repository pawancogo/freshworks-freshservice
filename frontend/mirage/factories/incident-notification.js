import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	incident_id() {
		return faker.random.number({ min: 0, max: 999 });
	},
	status() {
		return 1;
	},
	updatedAt() {
		let currentDate = new Date();
		return currentDate.toISOString();
	},
	updatedBy() {
		return 0;
	},
	group_notifications() {
		return [{
			"group_id": 11,
			"schedule_id": 3,
			"status": {
					"id": 2,
					"name": "Acknowledged"
			},
			"responder_group": true,
			"updatedBy": 0,
			"updatedAt": (new Date()).toISOString(),
			"acknowledgedBy": 1,
			"acknowledgedAt": '2024-10-21T14:30:32Z',
			"shifts": [{
				"id": faker.random.number({ min: 0, max: 999 }),
				"name": faker.random.word()
			},{
				"id": faker.random.number({ min: 0, max: 999 }),
				"name": faker.random.word()
			},{
				"id": faker.random.number({ min: 0, max: 999 }),
				"name": faker.random.word()
			}],
			"notifications": null
		}, {
			"group_id": 9,
			"schedule_id": 2,
			"status": {
					"id": 1,
					"name": "Pending"
			},
			"responder_group": true,
			"updatedBy": 0,
			"updatedAt": (new Date()).toISOString(),
			"acknowledgedBy": 0,
			"acknowledgedAt": null,
			"shifts": [],
			"notifications": null
		}]
	},
	agent_notifications() {
		return [{
			"id": faker.random.number({ min: 0, max: 999 }),
			"user": {
				"id": 1,
				"name": "Support"
			},
			"status": {
				"id": 2,
				"name": "Acknowledged"
			},
			"updatedBy": 1,
			"updatedAt": (new Date()).toISOString(),
			"acknowledgedAt": null
		}]
	},
	withOncallNotification: trait({
		afterCreate(incidentNotifications) {
			incidentNotifications.group_notifications.push({
				"group_id": 9,
				"schedule_id": 1,
				"status": {
						"id": 1,
						"name": "Pending"
				},
				"responder_group": false, //False indicates, its a ticket assigned group
				"updatedBy": 0,
				"updatedAt": (new Date()).toISOString(),
				"acknowledgedBy": 0,
				"acknowledgedAt": null,
				"shifts": [{
					"id": faker.random.number({ min: 0, max: 999 }),
					"name": faker.random.word()
				},{
					"id": faker.random.number({ min: 0, max: 999 }),
					"name": faker.random.word()
				},{
					"id": faker.random.number({ min: 0, max: 999 }),
					"name": faker.random.word()
				}],
				"notifications": null
			})
		}
	}),
});