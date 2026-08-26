import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { reads } from 'macro-decorators';

import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';
import { SHIFT_ROSTER_RESTRICTION_TYPE, CUSTOM_ROTATION_MAX_LIMIT } from 'freshservice/constants/admin/itom/shift';

const TIME_INTERVAL = 30;
const INITIAL_TIME = '00:00';
const END_TIME = '23:59';
export default class OncallScheduleRosterRotationTypeComponent extends Component {
	hintConfig = {
		shiftRestrictionType: 'ui-components/form-fields/field-hint',
		name: 'ui-components/form-fields/field-hint',
	};

	@service currentAccount;
	@service intl;

	@reads('args.rosterModel') rosterModel;
	@reads('args.rosterModel.rotationType') selectedRotationType;

	@tracked timeFieldOptions = {
		firstOption: INITIAL_TIME,
		lastOption: END_TIME,
		step: `00:${TIME_INTERVAL}`,
		twentyFourHrFormat: false,
		timeOnly: true,
	};

	get showDeleteShiftTimesBtn() {
		return this.rosterModel.shiftTimes.length > 1;
	}

	get showSubRotationTypeFields() {
		return this.selectedRotationType === 'DAILY';
	}

	get handOffMsg() {
		const handOffMsg = {
			CUSTOM: {
				message: 'fs.oncall_schedule.shift.roster.hand_off.custom',
				options: {
					handOff: this.rosterModel.customRotationLength,
					dayweek: this.rosterModel.customRotationType,
				},
			},
			MONTHLY: {
				message: 'fs.oncall_schedule.shift.roster.hand_off.monthly',
				options: {
					handOff: this.args.handOff,
				},
			},
			WEEKLY: {
				message: 'fs.oncall_schedule.shift.roster.hand_off.dayweek',
				options: {
					handOff: this.args.handOff,
					dayweek: this.intl.t(
						`fs.oncall_schedule.shift.roster.days.${this.args.rosterModel.handOffDay}`
					),
				},
			},
			DAILY: {
				message: 'fs.oncall_schedule.shift.roster.hand_off.daily',
				options: {
					handOff: this.args.handOff,
				},
			},
		};
		return this.intl.t(
			handOffMsg[this.selectedRotationType].message,
			handOffMsg[this.selectedRotationType].options
		);
	}

	get rotationTypeOptions() {
		return SCHEDULE_CONSTANTS.ROTATION_TYPE.reduce((acc, type) => {
			acc.push({
				code: type,
				name: this.intl.t(
					`fs.oncall_schedule.shift.roster.rotation_types.${type}`
				),
			});
			return acc;
		}, []);
	}

	get rotationDayOptions() {
		return SCHEDULE_CONSTANTS.DAYS_OF_THE_WEEK.map((day) => {
			return {
				code: day,
				name: this.intl.t(`fs.oncall_schedule.shift.roster.days.${day}`),
			};
		});
	}

	get rotationCustomOptions() {
		return SCHEDULE_CONSTANTS.CUSTOM_ROTATION.reduce((acc, opt) => {
			acc.push({
				code: opt,
				name: this.intl.t(
					`fs.oncall_schedule.shift.roster.custom_rotation.${opt}`
				),
			});
			return acc;
		}, []);
	}

	get rotationMonthDateOptions() {
		return [...Array(32).keys()].slice(1);
	}

	get shiftRestrictionTypeOptions() {
		return SHIFT_ROSTER_RESTRICTION_TYPE.map((restrictionType) => {
			return {
				id: restrictionType.id,
				value: this.intl.t(restrictionType.value),
			};
		});
	}

	get monthlyRotationTranslatedText() {
		const translatedText = this.intl
			.t('fs.oncall_schedule.shift.roster.monthly_rotation', { date: '|' })
			.split('|');
		return { prefix: translatedText[0], suffix: translatedText[1] };
	}

	get isShiftRestrictionTypeBusinessHour() {
		return ['BUSINESS_HOUR', 'NON_BUSINESS_HOUR'].includes(
			this.rosterModel.shiftRestrictionType
		);
	}

	get isShiftRestrictionTypeWeekOrDay() {
		return ['DAY', 'WEEK'].includes(this.rosterModel.shiftRestrictionType);
	}

	/**
	 * For Custom shift restriction type, remove shift time
	 * @param {*} shiftTime
	 */
	@action
	removeShiftTime(shiftTime) {
		this.rosterModel.shiftTimes.removeObject(shiftTime);
		this.args.onUpdate();
		this.args.onRosterChange?.();
	}

	/**
	 * For Custom WEEK shift restriction type, add shift time
	 * When we add shift time, we check the day value in the last added shift time
	 * and increament the day to next day for adding the next shift time.
	 *
	 * Eg- shift time 1 ---->  MON 12am to MON 11:59pm
	 * then shift time 2 ----> TUE 12am to TUE 11:59pm
	 *
	 * For Custom DAY shift restriction type,
	 * same value will be copied from the previous
	 */
	@action
	addNewShiftTime() {
		if (this.rosterModel.shiftRestrictionType === 'WEEK') {
			const lastShiftTime = this.rosterModel.shiftTimes.lastObject;
			const indexInRotationDayOption = this.rotationDayOptions.findIndex(
				(day) => day.code === lastShiftTime.startDay
			);
			const rotationDayToAdd =
				this.rotationDayOptions[indexInRotationDayOption + 1] ||
				this.rotationDayOptions[0];
			this.rosterModel.shiftTimes.addObject({
				end_day: rotationDayToAdd.code,
				end_time: lastShiftTime.endTime,
				start_day: rotationDayToAdd.code,
				start_time: lastShiftTime.startTime,
			});
		} else {
			this.rosterModel.shiftTimes.addObject({
				end_day: null,
				end_time: END_TIME,
				start_day: null,
				start_time: INITIAL_TIME,
			});
		}

		this.args.onUpdate();
		this.args.onRosterChange?.();
	}

	/**
	 * On change of shiftRestrictionType,
	 * if it is Custom, add an entry to shiftTimes,
	 * disable timezone if it is business or non business hour
	 */
	@action
	onChangeShiftRestrictionType() {
		if (this.rosterModel.shiftRestrictionType === 'WEEK') {
			this.rosterModel.shiftTimes = [
				{
					end_day: 'MON',
					end_time: END_TIME,
					start_day: 'MON',
					start_time: INITIAL_TIME,
				},
			];
		} else if (this.rosterModel.shiftRestrictionType === 'DAY') {
			this.rosterModel.shiftTimes = [
				{
					end_day: null,
					end_time: END_TIME,
					start_day: null,
					start_time: INITIAL_TIME,
				},
			];
		}
		this.args.disableTimezoneCB();
		this.args.onUpdate();
		this.args.onRosterChange?.();
	}

	/**
	 * Validation for custom shift restriction type
	 * @param {*} shiftTime
	 * @param {*} index
	 */
	@action
	customShiftRestrictionUpdate(shiftTime, index) {
		const showRedBorder =
			shiftTime['startTime'] === shiftTime['endTime'] &&
			shiftTime['startDay'] === shiftTime['endDay'];
		set(
			this.rosterModel.shiftTimes.objectAt(index),
			'showError',
			showRedBorder
		);
		shiftTime.notifyPropertyChange('showError');
		if (!showRedBorder) {
			this.args.onUpdate();
			this.args.onRosterChange?.();
		}
	}
	
	/**
	 * Custom rotation length should not be less than 0 and should be within limit of rotation type
	 * @param {*} rosterModel
	 * @param {*} key
	 * @param {*} customRotationValue
	 */
	@action
	validateAndUpdateCustomRotation(rosterModel, key, customRotationValue) {
		if (
			key == 'customRotationLength' &&
			customRotationValue > 0 &&
			this.isValidCustomRotation(
				rosterModel.customRotationType,
				customRotationValue
			)
		) {
			rosterModel[key] = customRotationValue;
			this.args.onUpdate();
			this.args.onRosterChange?.();
		} else if(key == 'customRotationType'){
			rosterModel[key] = customRotationValue;
			rosterModel.customRotationLength = this.isValidCustomRotation(
				customRotationValue,
				rosterModel.customRotationLength
			)
				? rosterModel.customRotationLength
				: 1;
			this.args.onUpdate();
			this.args.onRosterChange?.();
		}
	}

	isValidCustomRotation(customRotationType, customRotationLength) {
		return customRotationLength <= CUSTOM_ROTATION_MAX_LIMIT[customRotationType];
	}
}
