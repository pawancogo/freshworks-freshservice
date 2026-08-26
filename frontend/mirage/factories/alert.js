import { Factory, trait } from "ember-cli-mirage";
import faker from "faker";

const severities = ["ok", "warning", "error", "critical"];
const states = ["open", "resolved", "reopen"];
export default Factory.extend({
	id(i) {
		return ++i;
	},
	uuid() {
		return faker.random.uuid();
	},
	displayId(i) {
		return `#Alert-${++i}`;
	},
	assets(i) {
		return [{id: i}]
	},
	message() {
		return faker.lorem.sentence();
	},
	subject() {
		return faker.lorem.sentence();
	},
	archived() {
		return false;
	},
	description() {
		return faker.lorem.paragraph(4);
	},
	acknowledgedBy(){
		return null;
	},
	severity() {
		return faker.random.arrayElement(severities);
	},
	notesCount(){
		return faker.random.number({ min: 0, max: 999 });
	},
	occurrenceTime() {
		return faker.date.past().toISOString();
	},
	updatedAt() {
		return faker.date.past().toISOString();
	},
	createdAt() {
		return faker.date.past().toISOString();
	},
	resource() {
		return faker.random.word();
	},
	resourceAssetId() {
		return null;
	},
	hostname() {
		return faker.internet.url();
	},
	businessService() {
		return [faker.commerce.department(), faker.commerce.department()];
	},
	tags() {
		return [faker.company.bsNoun(), faker.company.bsNoun()];
	},
	additionalInfo() {
		return {
			[`${faker.random.word()}`]: faker.random.word(),
			[`${faker.random.word()}`]: faker.random.word(),
			[`${faker.random.word()}`]: faker.random.word(),
		};
	},
	metricName() {
		return faker.random.word();
	},
	state() {
		return faker.random.arrayElement(states);
	},
	metricValue() {
		return faker.random.number({ min: 1, max: 99 });
	},
	alertGroupKey() {
		const randomNumber = faker.random.number({ min: 0, max: 0 });
		const randomAlphaNumChars = faker.random.alphaNumeric();
		return `${randomNumber}:${randomAlphaNumChars}`;
	},
	node() {
		return faker.random.word();
	},
	channel() {
		return this.sourceName === 'Email' ? 'email' : 'webhook';
	},
	alertProfileName() {
		return faker.random.word();
	},
	workspaceId(){
		return faker.random.number({ min: 7, max: 9 });
	},
	suppressed(){
		return false;
	},

	afterCreate(alert, server) {
		if (!(alert.integrationId && alert.integrationName)) {
			const integration = server.create('integration');
			alert.update({
				integrationId: integration.id,
				integrationName: integration.name,
				sourceName: integration.source?.name,
				sourceId: integration.source?.id
			});
		}
	},

	withAcknowledgedBy: trait({
		acknowledgedBy() {
			return faker.random.number({ min: 17, max: 21 })
		 }
	}),

	withIncident : trait({
		afterCreate(alert, server) {
			const ticket = server.create('ticket', { type: 'incident' })
			alert.update({
				incidentId: ticket.id,
				incidentType: ticket.type,
				incidentAttachedBy: faker.name.findName()
			})
		}
	}),

	withMajorIncident : trait({
		afterCreate(alert, server) {
			const ticket = server.create('ticket', { type: 'major_incident' })
			alert.update({
				incidentId: ticket.id,
				incidentType: ticket.type,
				incidentAttachedBy: faker.name.findName()
			})
		}
	}),

	withSuppressed: trait({
		suppressed(){
			return true;
		}
	}),

	withNoSubject: trait({
		subject(){
			return null;
		}
	}),

	withArchived: trait({
		archived(){
			return true;
		}
	}),

	withResourceAssetId: trait({
		resourceAssetId(){
			return faker.random.number({ min: 0, max: 9 });
		}
	}),

	withAssets: trait({
		afterCreate(alert, server) {
			const assets = server.createList('service', 3);
			alert.update({
				assets: assets.map((asset) => ({ id: asset.id }))
			})
		}
	}),

	withCustomFields: trait({
		customFields() {
			return {
				name: faker.random.word(),
				cpu_percentage: faker.random.number({ min: 18, max: 65 }),
				threshold: faker.random.number({ min: 0.1, max: 0.9, precision: 0.1 }),
				alert_date: faker.date.past().toISOString(),
				support_link: faker.internet.url(),
				custom_changelog: faker.lorem.sentence(),
				business_impact: faker.lorem.sentences(10)
			}
		}
	}),

	withLogs: trait({
		afterCreate(alert, server) {
			server.createList('alert-log', 3, { alert_id: alert.id });
		}
	})
});
