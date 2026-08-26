import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import moment from 'moment';
import { reads } from 'macro-decorators';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { getShiftAllEvents } from 'freshservice/utils/schedule';
import { convertTimeToUtc } from 'freshservice/utils/default-offset-date';
import { timeZone, timeZoneMap } from 'freshservice/constants/date-time';
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';

class ShiftObject {
	timezone;
	timezoneName;
	@tracked model;
	@tracked events;
	@tracked invalidShiftAgents;

	constructor({ model, timezone, timezoneName, invalidShiftAgents, events }) {
		this.model = model;
		this.timezone = timezone;
		this.timezoneName = timezoneName;
		this.invalidShiftAgents = invalidShiftAgents;
		this.events = events;
	}
}


export default class ShiftListComponent extends Component {

	wsUrlPrefix = null;
	previewURL;
	startDate = moment().startOf('week');
	endDate = moment().endOf('week');
	selectedShiftId;
	shifts;
	maxShiftCreationAllowed = 15;

	@service fetch;
	@service moment;
	@service('oncall-schedule') oncallScheduleService;
	@service flashMessages;
	@service agentsGroups;
	@service currentAccount;
	@service store;
	@service intl;

	@reads('args.schedule.id') scheduleId;
	@reads('args.schedule.agentGroupId') agentGroupId;

	@tracked shiftListMap;
	@tracked isInvalidPhModalOpen = false;
	@tracked invalidPhAgentsList = A([]);
	@tracked deleteModalActive = false;
	@tracked showEPBanner = false;

	get podRegionName() {
		return this.currentAccount.getPodRegion() === 'us' ? 'us' : 'all';
	}

	/**
	 * To update the phone number of invalid agents and updating the details
	 * in the shift model
	 */
	@(task(function* (payload) {
		const res = yield this.oncallScheduleService.saveContacts(payload);
		if (res?.users) {
			this.agentsGroups.fetchAgentsGroupsTask.perform();
			this.shifts.forEach((shift) => {
				this.oncallScheduleService.updateContactInfo(shift, res.users);
			});
			this.isInvalidPhModalOpen = false;
		} else if (res?.message) {
			this.flashMessages.danger(res.message);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop()) saveAgentContact;

	/**
	 * Get the shift events for the shift
	 */
	@(task(function* (previewParams, shiftModel) {
		if(!this.args.isTabActive) return;
		const res = yield this.oncallScheduleService.fetchShiftEvents.perform(this.wsUrlPrefix, this.previewURL, previewParams, shiftModel.serialize());
		if (res?.shift) {
			const shiftObj = this.shiftListMap[shiftModel.id];

			shiftObj.events = this.getShiftEvents(res.shift.rosters);
			shiftModel.rosters.forEach(ros => {
				ros.shiftEvents = shiftObj.events[ros.rosterType];
			});
			//After computation of roster events, assigning the shiftModel to shiftObj
			shiftObj.model = shiftModel;
			shiftObj.invalidShiftAgents = this.getInvalidShiftAgents(shiftModel);
		} else {
			this.getShiftEvents([]);
		}
	}).enqueue()) getPreview;

	/**
	 * Initial task to load data for the shift list
	 */
	@(task(function* () {
		const isPhoneNumberLibLoaded = yield this.oncallScheduleService.libPhoneNumberTaskInstance.isFinished;
		this.showEPBanner = this.oncallScheduleService.showEPBanner;
		this.oncallScheduleService.showEPBanner = false;
		if(isPhoneNumberLibLoaded) {
			this.shiftListMap = this.shifts.reduce((acc, shift) => {
				const shiftObj = new ShiftObject({
					model: shift,
					timezone: this.getTimeZone(shift.timezone),
					timezoneName: this.getTimeZoneName(shift.timezone),
					invalidShiftAgents: this.getInvalidShiftAgents(shift),
					events: this.getShiftEvents(shift.rosters)
				});
				set(acc, shift.id, shiftObj);
				return acc;
			}, {});
		}
	}).drop()) initTask;

	constructor() {
		super(...arguments);
		this.agentsGroups.fetchAgentsGroupsTask.perform();
		this.wsUrlPrefix = SCHEDULE_CONSTANTS.ONCALL_PATH.replace('{workspacePath}', workspaceUrlPrefix(true));
		/**
		 * If we don't use filter then in shiftListMap, it gives null object error.
		 */
		this.shifts = this.args.schedule.shifts.filter(shift => shift.id);
		this.initTask.perform();
	}

	/**
	 * Create the shift events of all 3 rosters
	 */
	getShiftEvents(rosters) {
		return getShiftAllEvents(rosters);
	}

	getTimeZone(shiftTimeZone) {
		const timezone = timeZone.find(zone => zone.value === shiftTimeZone);
		return timezone ? timezone.name : '';
	}

	getTimeZoneName(shiftTimezone) {
		return timeZoneMap[shiftTimezone];
	}

	/**
	 *
	 * @param {*} shift
	 * @returns List of agents who have invalid phone numbers
	 */
	getInvalidShiftAgents(shift) {
		return this.oncallScheduleService.getInvalidShiftAgents(shift);
	}

	/**
	 *
	 * @param {*} shift
	 * @param {*} res
	 * On shift event override success, update the model and fetch latest shift event
	 */
	onSaveSuccess(shift, res, rosterType) {
		res.rosters.find(ros => ros.rosterType === rosterType).shiftEventOverrides = A([]);
		set(shift, 'model', res);
		this.flashMessages.success(this.intl.t('fs.oncall_schedule.shift.success_shift_update'));
		this.fetchPreview(shift.model.id, this.startDate, this.endDate);
		//Every override save is a singular operation in the calender. If the user overrides the same event again, it should be a fresh ember store record.
		this.store.unloadAll('shift-event-override');
	}

	/**
	 *
	 * @param {*} shift
	 * On failure of shift event override
	 */
	onSaveFailure(shift) {
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		shift.model.rosters.forEach(roster => roster.shiftEventOverrides.forEach(override => override.rollbackAttributes()));
	}

	/**
	 *
	 * @param {*} shift
	 * @param {*} shiftOverrideModel
	 * @param {*} roster
	 * Save shift event override
	 */
	@action
	shiftOverride(shift, shiftOverrideModel, roster) {
		shift.model.rosters.find(ros => ros.rosterType === roster).shiftEventOverrides.pushObject(shiftOverrideModel);
		shift.model.override(shift.model)
			.then(() => this.onSaveSuccess(shift, shift.model, roster))
			.catch(() => this.onSaveFailure(shift));
	}

	/**
	 *
	 * @param {*} id
	 * @param {*} startDate
	 * @param {*} endDate
	 * To create the url for preview calender
	 */
	@action
	fetchPreview(id, startDate, endDate) {
		const shiftModel = this.shiftListMap[id].model;
		this.previewURL = SCHEDULE_CONSTANTS.SCHEDULE.api.previewUrl.replace('{schedule_id}', this.args.schedule.id).replace('{shift_id}', id);
		if (startDate && endDate) {
			this.startDate = startDate;
			this.endDate = endDate;
		}
		this.startDate = moment(this.startDate).format(SCHEDULE_CONSTANTS.DATETIME_FORMAT);
		this.endDate = moment(this.endDate).format(SCHEDULE_CONSTANTS.DATETIME_FORMAT);

		const startDateInUtc = convertTimeToUtc(this.startDate, timeZoneMap[shiftModel.timezone]);
		const endDateInUtc = convertTimeToUtc(this.endDate, timeZoneMap[shiftModel.timezone]);

		const previewParams = `?preview_start_date=${encodeURIComponent(startDateInUtc)}&preview_end_date=${encodeURIComponent(endDateInUtc)}`;
		this.getPreview.perform(previewParams, shiftModel);
	}

	/**
	 *
	 * @param {*} shiftAgents
	 * @param {*} event
	 * Open side modal for invalid phone number agents
	 */
	@action
	showInvalidPhUpdateModal(shiftAgents, event) {
		if (event.target.classList.contains('update_contact_link')) {
			this.invalidPhAgentsList = shiftAgents;
			this.isInvalidPhModalOpen = true;
		}
	}

	/**
	 *
	 * @param {*} event
	 * @param {*} shiftId
	 * User action for shift delete
	 */
	@action
	shiftAction(event, shiftId) {
		this.selectedShiftId = shiftId;
		if (event === 'delete') {
			this.deleteModalActive = true;
		}
	}

	/**
	 *
	 * @param {*} agents
	 * Get the list of agents whose numbers need to be updated
	 * and call save function
	 */
	@action
	updateAgentContact(agents) {
		let updatedAgents = this.oncallScheduleService.getAgentsToUpdate(agents);
		if (updatedAgents && updatedAgents.length) {
			this.saveAgentContact.perform({ users: updatedAgents });
		}
	}

	/**
	 * Perform delete shift action
	 */
	@action
	async deleteShift() {
		const isShiftDeleted = await this.oncallScheduleService.deleteShift.perform(this.selectedShiftId, this.args.schedule.id);
		if (isShiftDeleted) {
			this.flashMessages.success(this.intl.t('fs.oncall_schedule.shift.success_shift_delete'));
			this.args?.getSchedule.perform();
		}
		this.deleteModalActive = false;
	}

	@action
	showEPTab(event) {
		if (event.target.classList.contains('ep_link')) {
			document.querySelector('.tabs__item.escalation-policies').click();
		}
	}

}
