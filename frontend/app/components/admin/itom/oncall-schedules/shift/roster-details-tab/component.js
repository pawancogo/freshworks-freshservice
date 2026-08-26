import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import moment from 'moment';
import { debounce } from '@ember/runloop';

import { convertTimeToUtc } from 'freshservice/utils/default-offset-date';
import {
	getShiftAllEvents,
	removeShiftEventFromRoster,
	checkCustomCondition,
} from 'freshservice/utils/schedule';
import {
	timeZone,
	timeZoneMap,
	helpdeskDateFormats,
	helpdeskTimeFormats,
} from 'freshservice/constants/date-time';
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';
import { ROSTER_TYPE_MAP } from 'freshservice/constants/admin/itom/shift';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

const DATETIME_FORMAT = 'YYYY-MM-DDTHH:mm:00.000';
const TIME_INTERVAL = 30;
const INITIAL_TIME = '00:00';
const END_TIME = '23:59';
const PREVIEW_DEBOUNCE_MS = 500;

export default class RosterDetailsTab extends Component {
	@reads('args.scheduleId') scheduleId;
	@reads('args.editAction') editAction;
	@reads('args.cloneAction') cloneAction;
	@reads('args.shiftModel') shiftModel;
	@reads('args.onRegister') onRegister;

	wsUrlPrefix;
	startDate = moment().startOf('week').format(DATETIME_FORMAT);
	endDate = moment().endOf('week').format(DATETIME_FORMAT);
	dateTimeFieldOptions;
	timeOptions;

	@service store;
	@service dateTimeFormats;
	@service agentsGroups;
	@service flashMessages;
	@service('oncall-schedule') oncallScheduleService;
	@service intl;
	@service router;
	@service currentAccount;

	@tracked isInvalidPhWarningModalActive = false;
	@tracked isInvalidPhModalOpen = false;
	@tracked showEndDate = false;
	@tracked disableTimezone = false;
	@tracked disableSave = false;
	@tracked disableDate = false;
	@tracked invalidPhoneAgentList = A([]);
	@tracked shiftEvents = {};
	@tracked timezoneOptions = timeZone;
	@tracked rosterTypeCheck = {
		PRIMARY: false,
		SECONDARY: false,
		TERTIARY: false,
	};
	@tracked hasRosterChanges = false;

	/**
	 * handOffTime is used in rotationType to find out when the agent change happens
	 */
	get handOffTime() {
		return moment(this.shiftModel.startDate).format(
			this.dateTimeFormats.getFormat['timeWithHourMin']
		);
	}

	/**
	 * Shift timezone
	 */
	get timezone() {
		return timeZoneMap[this.shiftModel.timezone];
	}

	/**
	 * URL for the preview calender
	 */
	get previewURL() {
		const shiftId =
			this.shiftModel.id && !this.cloneAction ? this.shiftModel.id : '0';
		return SCHEDULE_CONSTANTS.SCHEDULE.api.previewUrl
			.replace('{schedule_id}', this.scheduleId)
			.replace('{shift_id}', shiftId);
	}

	/**
	 * Pod name to show message in update phone number side modal
	 */
	get podRegionName() {
		return this.currentAccount.getPodRegion() === 'us' ? 'us' : 'all';
	}

	/**
	 * Is invalid phone number alert shown
	 */
	get isInvalidPhBannerShown() {
		return this.invalidPhoneAgentList.length > 0;
	}

	/**
	 * Check if any shift roster has shift restriction type as business hour
	 */
	get isRestrictionBusinessHr() {
		return this.shiftModel.rosters.any((roster) =>
			['BUSINESS_HOUR', 'NON_BUSINESS_HOUR'].includes(
				roster.shiftRestrictionType
			)
		);
	}

	/**
	 * Check if the shift model or its rosters have any changes
	 */
	get hasAnyShiftChanges() {
		return (
			this.shiftModel.hasDirtyAttributes ||
			this.hasRosterChanges ||
			this.hasNestedRosterChanges
		);
	}

	/**
	 * Check if any rosters or their members have changes
	 */
	get hasNestedRosterChanges() {
		return this.shiftModel.rosters.any((roster) => {
			return (
				roster.hasDirtyAttributes ||
				roster.members.any((member) => member.hasDirtyAttributes)
			);
		});
	}

	/**
	 * Save shift,
	 * Validates the shift model and saves the shift
	 */
	@(task(function* (model) {
		const { validations } = yield model.validate();
		const isNotValidRoster = this.rosterValidationFunction();

		if (
			validations.isValid &&
			this.hasAnyShiftChanges &&
			!this.hasInvalidCustomShiftRestrictionTime(model) &&
			!isNotValidRoster
		) {
			model.name = model.name.trim();

			if (this.cloneAction) {
				model.startDate = this.shiftModel.startDate;
				if (this.shiftModel.endDate) model.endDate = this.shiftModel.endDate;
			}

			//Start and end time is converted to UTC based on the offset of timezone.
			this.convertShiftStartEndTimeToUtc(model, 'startDate', 'endDate');

			this.flashMessages.clearMessages();
			this.disableSave = true;

			try {
				yield model.save({
					adapterOptions: {
						schedule_id: this.scheduleId,
						mode: this.editAction ? 'edit' : 'create',
					},
				});
				this.onSaveSuccess(model);
				return { success: true };
			} catch (error) {
				this.onSaveFailure(error);
			} finally {
				this.disableSave = false;
			}
		} else {
			return { success: false, isValidationError: true };
		}
	}).drop())
	saveShift;

	/**
	 * Fetching shift events for preview calender
	 */
	@(task(function* (previewParams) {
		const modelSerialized = this.shiftModel.serialize();
		//In OCS module ShiftDto class is generated automatically, which expects name attribute as not null
		modelSerialized.name = modelSerialized.name || '';
		//Start and end time is converted to UTC based on the offset of timezone.
		this.convertShiftStartEndTimeToUtc(
			modelSerialized,
			'start_date',
			'end_date'
		);
		modelSerialized.rosters = modelSerialized.rosters.filter(
			(ros) => ros.members.length
		);
		const res = yield this.oncallScheduleService.fetchShiftEvents.perform(
			this.wsUrlPrefix,
			this.previewURL,
			previewParams,
			modelSerialized
		);
		if (res?.shift) {
			this.getShiftEvents(res.shift.rosters);
		}
	}).drop())
	getPreview;

	/**
	 * Init task for shift component, called from constructor
	 * 1.) Show/hide end date based on shift action
	 * 2.) Disable timezone based on shift action
	 * 3.) Validate phone number of agents
	 */
	@(task(function* () {
		yield this.agentsGroups.taskInstance;

		if (moment(this.shiftModel.startDate).isBefore(moment().startOf('day')))
			this.disableDate = true;

		if (this.editAction) {
			if (this.shiftModel.endDate) {
				this.showEndDate = true;
			}
			this.disableTimezone = true;
			this.disableDate = true;
		}

		if (this.cloneAction) {
			if (
				this.shiftModel.endDate &&
				moment(this.shiftModel.endDate).isAfter(moment())
			) {
				this.showEndDate = true;
			}
			this.disableDate = false;
			this.disableTimezoneCB();
		}

		this.oncallScheduleService.libPhoneNumberTaskInstance.then(() => {
			this.setInvalidIconForAgents();
			this.validateShiftAgentsPhoneNumber();
		});
	}).drop())
	initTask;

	constructor() {
		super(...arguments);
		this.wsUrlPrefix = SCHEDULE_CONSTANTS.ONCALL_PATH.replace(
			'{workspacePath}',
			workspaceUrlPrefix(true)
		);
		this.dateTimeFieldOptions = {
			dateFormat:
				helpdeskDateFormats[this.dateTimeFormats.currentAccount.dateFormat],
			allowClear: true,
			startYear: 2020,
			required: true,
			utc: false,
			placeholder: {
				date: this.intl.t('fs.common.placeholders.date'),
				time: this.intl.t('fs.common.placeholders.time'),
			},
			triggerUpdate: true,
			minDate: moment().add(-1, 'days'),
		};
		this.timeOptions = {
			firstOption: INITIAL_TIME,
			lastOption: END_TIME,
			step: `00:${TIME_INTERVAL}`,
			twentyFourHrFormat:
				helpdeskTimeFormats[this.dateTimeFormats.currentUser.timeFormat],
		};
		this.initTask.perform();

		// Register this component with the parent
		if (this.onRegister) {
			this.onRegister(this);
		}
	}

	/**
	 * --------------------------------------------------------------------------------------------------------------------------------------
	 * private functions
	 * --------------------------------------------------------------------------------------------------------------------------------------
	 */

	/**
	 * Iterate through the member list of each roster in shift model
	 * and set exclaimation icon for users having invalid phone numbers
	 */
	setInvalidIconForAgents() {
		this.shiftModel.rosters.forEach((roster) => {
			if (roster.members.length) {
				roster.members = roster.members.map((member) => {
					this.oncallScheduleService.setAgentInvalidIcon(member.user);
					return member;
				});
			}
		});
	}

	/**
	 * After save/update shift is success,
	 * show flash message and route to shift list page or shift detail page
	 */
	onSaveSuccess() {
		this.resetRosterChanges();
		let successText, warningText;
		if (this.editAction) {
			successText = this.intl.t(
				'fs.oncall_schedule.shift.success_shift_update'
			);
			warningText = this.isInvalidPhBannerShown
				? this.intl.t('fs.oncall_schedule.shift.success_shift_with_phone_error')
				: '';
		} else {
			this.oncallScheduleService.showEPBanner = true;
			successText = this.intl.t(
				'fs.oncall_schedule.shift.success_shift_create'
			);
		}

		if (this.editAction && this.isInvalidPhBannerShown) {
			this.flashMessages.warning(warningText);
		} else {
			this.flashMessages.success(successText);
		}

		this.router.transitionTo(
			'admin.itom.oncall-schedules.show',
			this.scheduleId
		);
	}

	/**
	 * On failure of shift save/update, show flash message
	 * @param {*} error
	 */
	onSaveFailure(error) {
		let duplicateNameError =
			error.errors && error.errors[0].detail.code === 'ocs_duplicate_shift';
		if (duplicateNameError) {
			this.flashMessages.danger(
				this.intl.t(`fs.oncall_schedule.shift.name_already_taken`)
			);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	/**
	 * Check if any errors are present in shiftTime for custom shiftRestrictionType
	 * @param {*} model
	 * @returns
	 */
	hasInvalidCustomShiftRestrictionTime(model) {
		return model.rosters.any((ros) => {
			return (
				ros.shiftTimes.any((shifttime) => shifttime.showError) ||
				checkCustomCondition(ros.customRotationType, ros.customRotationLength)
			);
		});
	}

	/**
	 * Save the updated contact info and update the shift model and ember store
	 * @param {*} payload
	 */
	async saveAgentContact(payload) {
		const res = await this.oncallScheduleService.saveContacts(payload);
		this.isInvalidPhModalOpen = false;
		if (res?.users) {
			this.oncallScheduleService.updateContactInfo(this.shiftModel, res.users);
			this.oncallScheduleService.updateAgentStore(res.users);
			this.validateShiftAgentsPhoneNumber();
		} else if (res?.message) {
			this.flashMessages.danger(res.message);
		} else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	/**
	 * Called for preview api and save model,
	 * converting the model start and end time to UTC
	 * @param {*} model
	 */
	convertShiftStartEndTimeToUtc(model, startDate, endDate) {
		if (model[startDate].slice(-1) !== 'Z') {
			//avoids converting to Utc if already in Utc
			model[startDate] = convertTimeToUtc(model[startDate], this.timezone);
			if (model[endDate])
				model[endDate] = convertTimeToUtc(model[endDate], this.timezone);
		}
	}

	/**
	 * Contruct the roster shift events using the utility function getShiftAllEvents
	 * @param {*} rosters
	 */
	getShiftEvents(rosters) {
		getShiftAllEvents(rosters, this.shiftEvents, true);
	}

	rosterValidationFunction() {
		//Check if any member is present in PRIMARY roster
		let rosterValue = !this.shiftModel.rosters.toArray()[0].members.length;
		set(this.rosterTypeCheck, ROSTER_TYPE_MAP[0], rosterValue);
		return rosterValue;
	}

	/**
	 * Mark that roster changes have been made
	 */
	markRosterChanges() {
		this.hasRosterChanges = true;
	}

	/**
	 * Reset roster changes tracking
	 */
	resetRosterChanges() {
		this.hasRosterChanges = false;
	}

	_clearPendingPromise() {
		this._pendingSaveResolve = null;
		this._pendingSaveReject = null;
		this._pendingSaveModel = null;
	}

	/**
	 * Internal method that executes the actual preview fetch logic
	 * Called by the debounced fetchPreview action
	 * @private
	 * @param {*} startDate
	 * @param {*} endDate
	 */
	_executeFetchPreview(_, startDate, endDate) {
		let membersPresent = false;
		if (startDate instanceof moment && endDate instanceof moment) {
			this.startDate = moment(startDate).format(DATETIME_FORMAT);
			this.endDate = moment(endDate).format(DATETIME_FORMAT);
		}
		this.shiftModel.rosters.forEach((ros) => {
			if (ros.members.length > 0) membersPresent = true;
			if (
				['BUSINESS_HOUR', 'NON_BUSINESS_HOUR'].includes(
					ros.shiftRestrictionType
				) &&
				!this.editAction
			) {
				set(
					this.shiftModel,
					'timezone',
					this.shiftModel.schedule.get('businessCalendar').timezone
				);
			}
		});

		const startDateInUtc = convertTimeToUtc(this.startDate, this.timezone);
		const endDateInUtc = convertTimeToUtc(this.endDate, this.timezone);

		if (membersPresent) {
			const urlParams = new URLSearchParams({
				preview_start_date: startDateInUtc,
				preview_end_date: endDateInUtc,
			});
			const previewParams = `?${urlParams.toString()}`;

			this.getPreview.perform(previewParams);
		} else {
			this.getShiftEvents([]);
		}
	}

	/**
	 * --------------------------------------------------------------------------------------------------------------------------------------
	 * @action functions
	 * --------------------------------------------------------------------------------------------------------------------------------------
	 */

	/**
	 * Check for invalid phone number of agents in the rosters
	 * and show invalid phone number banner
	 */
	@action
	validateShiftAgentsPhoneNumber() {
		this.invalidPhoneAgentList =
			this.oncallScheduleService.getInvalidShiftAgents(this.shiftModel);
	}

	/**
	 * Open the side modal for showing and updating the phone number of agents
	 * @param {*} event
	 */
	@action
	showInvalidAgentContactList(event) {
		if (event.target.classList.contains('update_contact_link')) {
			this.isInvalidPhModalOpen = true;
		}
	}

	/**
	 * Get the agent list from the side modal whose contacts needs to be updated
	 * @param {*} agents
	 */
	@action
	updateAgentContact(agents) {
		const updatedAgents = this.oncallScheduleService.getAgentsToUpdate(agents);
		if (updatedAgents?.length) {
			this.saveAgentContact({ users: updatedAgents });
		}
	}

	@action
	fixPhoneNumberIssues() {
		this.isInvalidPhWarningModalActive = false;
		this.isInvalidPhModalOpen = true;
		if (this._pendingSaveReject) {
			this._pendingSaveReject();
			this._clearPendingPromise();
		}
	}

	/**
	 * Get the start date and end date of the preview window ie. whole week
	 * (startDate and endDate is only passed as params from timeline component when we navigate to different weeks)
	 * and convert it into UTC time.
	 * Construct the preview params and call getPreview task
	 *
	 * This action is debounced to prevent excessive API calls during rapid user interactions
	 * @param {*} startDate
	 * @param {*} endDate
	 */
	@action
	fetchPreview(id, startDate, endDate) {
		debounce(
			this,
			this._executeFetchPreview,
			id,
			startDate,
			endDate,
			PREVIEW_DEBOUNCE_MS
		);
	}

	/**
	 * Add/Remove the override model from the shift model rosters based on the action.
	 * Validate phone number of overriden agents and call preview calender api
	 * @param {*} shiftOverrideModel
	 * @param {*} roster
	 */
	@action
	shiftOverride(shiftOverrideModel, roster) {
		const overrideRoster = this.shiftModel.rosters.find(
			(ros) => ros.rosterType == roster
		);
		/**
		 * To remove the object from the override list from FE and not calling preview api with DESTROY action
		 * since override id is 0 unless shift is saved and BE will not be able to handle it
		 */
		if (
			!shiftOverrideModel.event_id &&
			shiftOverrideModel.action === 'DESTROY'
		) {
			overrideRoster.shiftEventOverrides = removeShiftEventFromRoster(
				overrideRoster,
				shiftOverrideModel,
				'overrideFrom',
				'overrideTo'
			);
		} else {
			overrideRoster.shiftEventOverrides.pushObject(shiftOverrideModel);
		}

		this.validateShiftAgentsPhoneNumber();
		this.fetchPreview();
	}

	/**
	 * Show/Hide shift end date toggle
	 */
	@action
	toggleEndDate() {
		this.showEndDate = !this.showEndDate;
		this.shiftModel.endDate = this.showEndDate
			? moment().add(1, 'month').locale('en').format('YYYY-MM-DDT00:00:00.000')
			: undefined;
	}

	/**
	 * Based on the timezone selected,
	 * set this.startDate and this.endDate which may differ from timezone to timezone
	 * @param {*} model
	 * @param {*} key
	 * @param {*} value
	 */
	@action
	updateShiftTimezone(model, key, value) {
		if (key === 'timezone') {
			this.startDate = moment()
				.tz(timeZoneMap[value])
				.startOf('week')
				.format(DATETIME_FORMAT);
			this.endDate = moment()
				.tz(timeZoneMap[value])
				.endOf('week')
				.format(DATETIME_FORMAT);
			set(model, key, value);
		}
		this.fetchPreview();
	}

	/**
	 * If shift restriction type is set to BUSINESS_HOUR or NON_BUSINESS_HOUR for any roster,
	 * disable the timezone field. Shift will be calculated based on the timezone selected in the BUSINESS HOUR calendar
	 */
	@action
	disableTimezoneCB() {
		this.disableTimezone = this.isRestrictionBusinessHr || this.editAction;
	}

	@action
	onTabChange(tab) {
		document.getElementById(tab).scrollIntoView();
	}

	/**
	 * Called from template and show warning pop up if invalid phone number agents are present
	 * @param {*} model
	 */
	@action
	saveAction(model) {
		if (this.isInvalidPhBannerShown) {
			this.isInvalidPhWarningModalActive = true;
			// Return a promise that resolves when the modal save completes
			return new Promise((resolve, reject) => {
				this._pendingSaveResolve = resolve;
				this._pendingSaveReject = reject;
				this._pendingSaveModel = model;
			});
		} else {
			return this.saveShift.perform(model);
		}
	}

	@action
	onInvalidPhWarningModalSave(model) {
		this.isInvalidPhWarningModalActive = false;
		const savePromise = this.saveShift.perform(model || this._pendingSaveModel);

		// If there's a pending promise from saveAction, resolve/reject it
		if (this._pendingSaveResolve) {
			savePromise
				.then((result) => {
					this._pendingSaveResolve(result);
					this._clearPendingPromise();
				})
				.catch((error) => {
					this._pendingSaveReject(error);
					this._clearPendingPromise();
				});
		}

		return savePromise;
	}

	/**
	 * When copy primary roster link is clicked,
	 * it will copy all the properties from the primary roster into the rosterModel passed
	 * @param {*} rosterModel
	 */
	@action
	async replicatePrimaryRoster(rosterModel) {
		const primaryRoster = this.shiftModel.rosters.firstObject;
		this.shiftModel.rosters.forEach((roster) => {
			if (roster.get('rosterType') === rosterModel.rosterType) {
				set(rosterModel, 'rotationType', primaryRoster.get('rotationType'));
				set(
					rosterModel,
					'customRotationType',
					primaryRoster.get('customRotationType')
				);
				set(
					rosterModel,
					'customRotationLength',
					primaryRoster.get('customRotationLength')
				);
				set(
					rosterModel,
					'shiftRestrictionType',
					primaryRoster.get('shiftRestrictionType')
				);
				set(rosterModel, 'handOffDay', primaryRoster.get('handOffDay'));
				set(rosterModel, 'handOffDate', primaryRoster.get('handOffDate'));
				set(rosterModel, 'isOverride', primaryRoster.get('isOverride'));
				set(
					rosterModel,
					'shiftEventOverrides',
					primaryRoster.get('shiftEventOverrides')
				);

				//Since shift-time is a fragment, it cannot be directly assigned since, each fragment has a single owner
				//Hence creating a new fragment record and assigning the values from primary roster
				const primaryShiftTimes = primaryRoster.get('shiftTimes');
				const copiedShiftTimes = primaryShiftTimes.map((shiftTime) => {
					return this.store.createFragment(
						'fragments/oncall-schedule/shift-time',
						{
							start_day: shiftTime.get('startDay'),
							end_day: shiftTime.get('endDay'),
							start_time: shiftTime.get('startTime'),
							end_time: shiftTime.get('endTime'),
							shift_restriction_type: shiftTime.get('shiftRestrictionType'),
						}
					);
				});
				set(rosterModel, 'shiftTimes', copiedShiftTimes);
			}
		});
		this.markRosterChanges();
		this.fetchPreview();
	}

	@action
	updateRosterCheck(type, boolVal) {
		set(this.rosterTypeCheck, `${type}`, boolVal);
	}

	/**
	 * Action to be called when roster details are modified
	 * This ensures the shift is marked as having changes
	 */
	@action
	onRosterChange() {
		this.markRosterChanges();
	}
}
