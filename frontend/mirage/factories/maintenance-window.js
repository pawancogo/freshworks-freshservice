import { Factory, trait } from 'ember-cli-mirage';
import faker from 'faker';

export default Factory.extend({
	id(i) {
		return ++i;
	},
	name() {
		return faker.random.word();
	},
	description() {
		return faker.lorem.sentence(950);
	},
	locked() {
		return faker.random.boolean();
	},
	created_at() {
		return faker.date.past().toISOString();
	},
	updated_at() {
		return faker.date.past().toISOString();
	},
	start_time() {
		return faker.date.past().toISOString();
	},
	end_time() {
		return faker.date.past().toISOString();
	},
	alert_suppression() {
		return false;
	},
	/************* TRAITS **************/
	withStatusPageRef: trait({
		afterCreate(maintenanceWindow, server) {
			!maintenanceWindow.statusPageRef && maintenanceWindow.update({
				statusPageRef: server.create('status-maintenance')
			});
		}
	}),

	withWindowStartEndDates: trait({
		start_time() {
			const rangeStart = new Date();
			rangeStart.setDate(rangeStart.getDate() + 1);
			const rangeEnd = new Date();
			rangeEnd.setDate(rangeEnd.getDate() + 5);

			return faker.date.between(rangeStart.toISOString(), rangeEnd.toISOString()).toISOString();
		},

		end_time() {
			const rangeStart = new Date();
			rangeStart.setDate(rangeStart.getDate() + 6);
			const rangeEnd = new Date();
			rangeEnd.setDate(rangeEnd.getDate() + 10);

			return faker.date.between(rangeStart.toISOString(), rangeEnd.toISOString()).toISOString();
		},

		locked() {
			return false;
		},

		show_window() {
			return true;
		}
	}),

	withStatusPageRefId: trait({
		afterCreate(maintenanceWindow, server) {
			const newStatusPageRef = server.create('status-maintenance', { started_at: maintenanceWindow.start_time, ended_at: maintenanceWindow.end_time });
			!maintenanceWindow.status_page_ref_id && maintenanceWindow.update({
				status_page_ref_id: newStatusPageRef.id
			});
		}
	}),

	withAlertSuppressionEnabled: trait({
		alert_suppression() {
			return true;
		}
	}),
});
