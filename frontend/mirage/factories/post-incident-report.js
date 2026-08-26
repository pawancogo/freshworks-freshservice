import { Factory, trait } from 'miragejs';
import faker from 'faker';

export default Factory.extend({
	subject() {
		return faker.lorem.words(4);
	},
	contentHtml() {
		faker.lorem.paragraphs(2);
	},
	ticket_id(i) {
		return i + 1;
	},
	state: 1,
	approval_status: 4,
	workspace_id: 1,
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	afterCreate(postIncidentReport, server) {
		!postIncidentReport.user && postIncidentReport.update({
			user: server.create('agent')
		});
	  !postIncidentReport.updatedBy &&
		postIncidentReport.update({
			updatedBy: server.create('agent'),
		});
		if (!postIncidentReport.ticket) {
			const ticket = server.create('ticket', { type: 'major_incident' });
			postIncidentReport.update({ ticket });
		}
	},

	withImpactedServices: trait({
		impacted_services: ['service1', 'service2']
	}),
});



