import { set } from '@ember/object';
import { ROSTER_TYPE_MAP } from 'freshservice/constants/admin/itom/shift';
import { timeZoneMap } from 'freshservice/constants/date-time';
import { getOffset } from 'freshservice/utils/default-offset-date';
import moment from 'moment';
import agentsGroupsFixture from 'freshservice/mirage/fixtures/agents_groups';

const DATETIME_FORMAT = 'YYYY-MM-DDTHH:mm:00.000';

/**
 * Helper function to get agent data from fixture
 * @param {Number} agentId - Agent ID from fixture
 * @returns {Object} Agent data
 */
export function getFixtureAgent(agentId) {
	const agent = agentsGroupsFixture.agents.find(a => a.id === agentId);
	if (!agent) {
		throw new Error(`Agent with ID ${agentId} not found in agents_groups fixture`);
	}
	return agent;
}

/**
 * Helper function to create a shift event dynamically using fixture agent data
 * @param {Object} options - Event configuration options
 * @param {String} timezone - Timezone for the event
 * @returns {Object} Shift event object
 */
export function createShiftEvent(options, timezone) {
	const {
		id,
		agentId,
		daysFromNow = 2,
		durationHours = 8,
		overridden = false,
	} = options;

	const agent = getFixtureAgent(agentId);

	const currentTime = moment().tz(timezone);
	const startTime = currentTime.clone().add(daysFromNow, 'days');
	const endTime = startTime.clone().add(durationHours, 'hours');

	return {
		id,
		user: {
			product_user_id: agent.id,
			name: agent.name,
			email: agent.email,
			mobile: agent.mobile || agent.phone || `+1${Math.floor(Math.random() * 9000000000 + 1000000000)}`,
		},
		event_start_date_time: startTime.utc().format(DATETIME_FORMAT),
		event_end_date_time: endTime.utc().format(DATETIME_FORMAT),
		overridden,
		showTooltip: false,
	};
}

/**
 * Create shift events for testing using fixture agent data
 * @param {String} timezone - Timezone for events
 * @returns {Object} Shift events by roster type
 */
export function createTestShiftEvents(timezone) {
	return {
		PRIMARY: [
			createShiftEvent({
				id: 101,
				agentId: 17, // Agent One from fixture
				daysFromNow: 2,
				durationHours: 8,
				overridden: false,
			}, timezone),
			createShiftEvent({
				id: 102,
				agentId: 30, // Agent Five from fixture
				daysFromNow: 3,
				durationHours: 12,
				overridden: true,
			}, timezone),
		],
		SECONDARY: [
			createShiftEvent({
				id: 201,
				agentId: 21, // Thomas from fixture
				daysFromNow: 4,
				durationHours: 6,
				overridden: false,
			}, timezone),
		],
		TERTIARY: [],
	};
}

/**
 * Return schedule data with or without shift
 * @param {*} withShifts 
 * @returns 
 */
export async function getScheduleData(withShifts) {
	let createdSchedule;
	if (withShifts) {
		createdSchedule = this.server.create('schedule', 'withShifts');
	} else {
		createdSchedule = this.server.create('schedule');
	}
	const schedule = await this.store.findRecord('schedule', createdSchedule.id);
	return schedule;
}

/**
 * Return a new shift object with schedule and empty rosters 
 * @param {*} schedule 
 * @returns 
 */
export function getNewShiftData(schedule) {
	const shift = this.store.createRecord('shift', {
		schedule,
	});

	const rostersList = [];
	for (let key in ROSTER_TYPE_MAP) {
		rostersList.push(
			this.store.createRecord('roster', {
				rosterType: ROSTER_TYPE_MAP[key],
			})
		);
	}
	shift.rosters.pushObjects(rostersList);
	return shift;
}

/**
 * Clone the passed shift and add empty rosters which are not present
 * @param {*} shift 
 * @param {*} schedule 
 * @returns 
 */
export async function createCloneShiftData(shift, schedule) {
	const modelCopy = await shift.copy(true, {
		overwrite: {
			name: `${this.intl.t('fs.common.copy_of')} ${shift.name}`,
			schedule,
		},
		relationships: {
			rosters: {
				deep: true,
			},
			escalation_path: {
				deep: true,
				overwrite: {
					_id: null,
				},
			},
		},
	});
	buildRoster(modelCopy, this.oncallScheduleService, shift.startDate, shift.endDate, shift.timezone, 'clone');
	return modelCopy;
}

/**
 * Return shift model from the schedule.
 * @param {*} schedule 
 * @param {*} oncallScheduleService 
 * @returns 
 */
export function constructShiftData(schedule, oncallScheduleService) {
	const shift = schedule.shifts.firstObject;
	buildRoster(shift, oncallScheduleService, shift.startDate, shift.endDate, shift.timezone);
	return shift;
}

/**
 * Build all the rosters of the shift and populate start and end date of shift based on timezone
 * @param {*} shift 
 * @param {*} oncallScheduleService 
 * @param {*} startDate 
 * @param {*} endDate 
 * @param {*} timezone 
 * @param {*} action 
 * @returns 
 */
function buildRoster(shift, oncallScheduleService, startDate, endDate, timezone, action) {
	const tempRosters = oncallScheduleService.buildShiftRoster(shift);
	set(shift, 'rosters', tempRosters);
	const offset = getOffset(timeZoneMap[timezone]);
	const shiftDate = startDate;
	shift.startDate = moment
		.tz(shiftDate, timeZoneMap[timezone])
		.utcOffset(offset)
		.locale('en')
		.format(DATETIME_FORMAT);
	shift.endDate = moment
		.tz(action==='clone' ? endDate : shiftDate, timeZoneMap[timezone])
		.add(1, 'year')
		.utcOffset(offset)
		.locale('en')
		.format(DATETIME_FORMAT);
}