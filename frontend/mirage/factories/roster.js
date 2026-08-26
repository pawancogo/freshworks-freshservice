import { Factory } from 'ember-cli-mirage';
import faker from 'faker';
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';
import { SHIFT_ROSTER_RESTRICTION_TYPE } from 'freshservice/constants/admin/itom/shift';

export default Factory.extend({
	rotation_type() {
		return faker.random.arrayElement(SCHEDULE_CONSTANTS.ROTATION_TYPE);
	},
	custom_rotation_type() {
		return faker.random.arrayElement(SCHEDULE_CONSTANTS.CUSTOM_ROTATION);
	},
	custom_rotation_length() {
		return faker.random.number({ min: 1, max: 10 });
	},
	hand_off_date() {
		return faker.random.number({ min: 1, max: 30 });
	},
	shift_restriction_type() {
		return faker.random.arrayElement(SHIFT_ROSTER_RESTRICTION_TYPE);
	},
	hand_off_day() {
		return faker.random.arrayElement(SCHEDULE_CONSTANTS.DAYS_OF_THE_WEEK);
	},
	roster_type() {
		return 'PRIMARY';
	},
	shift_times() {
		return [];
	},
	shift_events() {
		return []
	},
	shift_event_overrides() {
		return [];
	},
	afterCreate(roster, server) {
		if(!roster.members.length) {
			roster.update({
				members: server.createList('member', 1, {
					roster_type: roster.roster_type
				})
			});
		}
		let currentDate = new Date();
		let rosterUser = roster.members.models[0].user;
		const shift_events = [{
			id: faker.random.number(),
			user: {
				id: rosterUser.id,
				name: rosterUser.name,
				email: rosterUser.email,
				second_email: null,
				product_user_id: rosterUser.id,
				phone: rosterUser.phone,
				mobile: rosterUser.mobile,
				agent: true,
				group_ids: null
			},
			//event_start_date_time should be ideally shift.startDate. TODO: Find a better way to get shift start date 
			event_start_date_time: currentDate.toISOString(),
			event_end_date_time: faker.date.future().toISOString(),
		}];
		roster.update({shift_events});
	},
});