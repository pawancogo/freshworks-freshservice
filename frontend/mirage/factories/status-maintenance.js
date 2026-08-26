import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';
import moment from 'moment';
import { STATUS_MAINTENANCE_STATUS } from 'freshservice/constants/admin/status-page/maintenance'

export default Factory.extend({
	title() {
		return faker.random.word();
	},
	description() {
		return faker.lorem.sentence(950);
	},
	status(status) {
		return status || STATUS_MAINTENANCE_STATUS.ONGOING;
	},
	created_at() {
		return moment().subtract(10, 'days').toISOString();
	},
	updated_at() {
		return this.created_at;
	},
	started_at() {
		return moment().subtract(5, 'days').toISOString();
	},
	ended_at() {
		return moment().add(5, 'days').toISOString();
	},

	afterCreate(statusMaintenance, server) {
		!statusMaintenance.user && statusMaintenance.update({
			user: server.create('agent')
		});
		statusMaintenance.update({
			human_display_id: `#SPM-${statusMaintenance.id}`,
			user_id: statusMaintenance.user.id
		});
	},

	withNotifications: trait({
		afterCreate(statusMaintenance, server) {
			!statusMaintenance.notifications.length && statusMaintenance.update({
				notifications: server.createList('status-maintenance-notification', 2)
			});
		}
	}),
});
