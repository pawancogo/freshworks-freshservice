import { Factory } from 'ember-cli-mirage';
import faker from 'faker';
import moment from 'moment';

export default Factory.extend({
	title() {
		return faker.random.word();
	},
	description() {
		return faker.lorem.sentence(950);
	},
	status() {
		// default status
		return 1;
	},
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		// Generate updated_at after created_at
		const createdAt = moment(this.created_at);
		const updatedAt = faker.date
			.between(createdAt.toDate(), moment().toDate())
			.toISOString();
		return updatedAt;
	},
	started_at() {
		return faker.date.past().toISOString();
	},
	ended_at() {
		return faker.date.past().toISOString();
	},
	duration() {
		return faker.random.number({ min: 0, max: 5 });
	},
	human_display_id() {
		return `#SPI-${this.id}`;
	},

	afterCreate(statusIncident, server) {
		!statusIncident.updatedBy &&
			statusIncident.update({
				user: server.create('agent'),
			});
		if (!statusIncident.ticket) {
			const ticket = server.create('ticket', { type: 'incident' });
			statusIncident.update({ ticket });
		}
		if (!statusIncident.user_id) {
			const agent = server.create('agent');
			statusIncident.user_id = agent.id;
		}
		statusIncident.external_display_id = statusIncident.ticket.display_id;
		statusIncident.external_id = statusIncident.ticket.id;
	},
});
