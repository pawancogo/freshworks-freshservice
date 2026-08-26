import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action, set} from '@ember/object';
import { tracked } from '@glimmer/tracking';
import moment from 'moment';
import SCHEDULE_CONSTANTS from 'freshservice/constants/admin/itom/oncall-schedules';
import hashCode from 'freshservice/utils/hash-code';
import { removeShiftEventFromRoster } from 'freshservice/utils/schedule';
import { getOffset, convertTimeToUtc, convertUtcToLocalTime } from 'freshservice/utils/default-offset-date';

const DATETIME_FORMAT = 'YYYY-MM-DDTHH:mm:00.000';
export class ShiftEventOverride {
    constructor(startDate, endDate, user) {
        this.overrideFrom = startDate;
        this.overrideTo =  endDate;
        this.user = user;
    }
}

export default class AdminItomOnCallSchedulesTimelineInfoComponent extends Component {
    @service store;
    @service dateTimeFormats;
    @service intl;
    @service currentAccount;
    @service currentUser;
    @service agentsGroups;
    @service('oncall-schedule') oncallScheduleService;

    agentColorCount = SCHEDULE_CONSTANTS.AGENT_AVATAR_BG_COLORS_COUNT;
    timezone = this.args.timezone;
    userModel;
    timeFormat = this.currentUser.timeFormat || this.currentAccount.timeFormat || "12h";    // default: 12h
		shiftStartDate = '';
		shiftEndDate = '';

		@tracked disableSaveBtn = false;
    @tracked edit = false;
    @tracked overrideModel;
    @tracked selectedAgent;
		@tracked errorMessage;
		@tracked startTimeError = false;
		@tracked endTimeError = false;
		@tracked isValidDate = true;

	@tracked dateTimeFieldOptions = {
		dateFormat: this.currentAccount.accountDateFormat,
		allowClear: true,
		startYear: 2020,
        required: true,
        minDate: moment(this.args.startDate).startOf('day'),
        maxDate:'',
        utc: false,
		placeholder: {
			date: this.intl.t('fs.common.placeholders.date'),
			time: this.intl.t('fs.common.placeholders.time'),
		},
		triggerUpdate: true
    };
    @tracked formOptions = {
		firstOption: '00:00',
		lastOption: '00:00',
		step: '00:30',
		twentyFourHrFormat: false
	}
    constructor() {
        super(...arguments);
        this.userModel = this.store.peekRecord('agent',this.args.eventInfo.user.product_user_id);
				this.shiftStartDate = convertUtcToLocalTime(this.args.startDate, this.timezone);
				this.shiftEndDate = this.args.endDate ? convertUtcToLocalTime(this.args.endDate, this.timezone) : '';
        if(!this.userModel){
            this.userModel = this.store.findRecord("user",this.args.eventInfo.user.product_user_id);
        }
        this.formOptions.twentyFourHrFormat = (this.timeFormat != '12h');

				const startEventDate = convertUtcToLocalTime(this.args.eventInfo.event_start_date_time, this.timezone);
				const currentTimeOfTimezone = moment().tz(this.timezone).format(DATETIME_FORMAT);
				//If the current date is after the shift event has started, populate the edit override date with current date-time
				const currentStartEventDate = moment(startEventDate).isBefore(currentTimeOfTimezone) ? this.roundTimeToNextHalfHour(currentTimeOfTimezone) : startEventDate;

				const endEventDate = convertUtcToLocalTime(this.args.eventInfo.event_end_date_time, this.timezone);

				this.overrideModel = this.store.createRecord('shift-event-override', new ShiftEventOverride(currentStartEventDate, endEventDate, this.userModel));

				if(this.args.eventInfo.id){
					/**
					 * id is changed to event_id since id is a reserved keyword for ember
					 * and when we assign a predefined id to a ember model,
					 * it gives conflicting assertion error,
					 * To support BE, the event_id is converted to id in the serializer
					 */
          this.overrideModel.event_id = this.args.eventInfo.id;
        }
        this.selectedAgent = {
            id: this.overrideModel.user.id,
            displayName: this.overrideModel.user.displayName
        }
        if(this.args.endDate){
            set(this, 'dateTimeFieldOptions.maxDate', moment(this.args.endDate));
        }
        this.updateAvatarUrl();
    }

		get hasOverridePrivilege() {
			return this.currentUser.hasAbility('override_shifts');
		}

    get groupedAgents() {
			return this.agentsGroups.getAgentsByGroup(this.args.agentGroupId.toString(), this.oncallScheduleService.restrictBusinessAgents);
    }

    get isPastDate(){
        return moment.tz(this.args.eventInfo.event_end_date_time, this.timezone).isSameOrBefore(moment().tz(this.timezone));
    }

    get agentClass(){
        let name = this.args.eventInfo.user.name;
        let hash = hashCode(name)
        let index = Math.abs(hash % 25);
        return `border-col-${index}`;
    }

    get startTime(){
        const date = this.timezoneOffset > 0 ? moment(this.args.eventInfo.event_start_date_time).utc().add(this.timezoneOffset, 'minutes') : moment(this.args.eventInfo.event_start_date_time).utc().subtract(-this.timezoneOffset, 'minutes');
		return date.format(this.dateTimeFormats.getFormat["dateWithoutDay"]) + " " + date.format(this.dateTimeFormats.getFormat["timeWithHourMin"]);
    }

    get endTime(){
        const date = this.timezoneOffset > 0 ? moment(this.args.eventInfo.event_end_date_time).utc().add(this.timezoneOffset, 'minutes') : moment(this.args.eventInfo.event_end_date_time).utc().subtract(-this.timezoneOffset, 'minutes');
		return date.format(this.dateTimeFormats.getFormat["dateWithoutDay"]) + " " + date.format(this.dateTimeFormats.getFormat["timeWithHourMin"]);
    }

    get timezoneOffset() {
        return getOffset(this.timezone);
	}


	isValidDateRange() {
		const setValues = (errMsg, isStartErr, isEndErr) => {
			this.errorMessage = errMsg;
			this.startTimeError = isStartErr;
			this.endTimeError = isEndErr;
		}
		setValues('', false, false);
		const currentTime = moment().tz(this.timezone).format(DATETIME_FORMAT);
			if (moment(this.overrideModel.overrideFrom).isBefore(this.shiftStartDate)) {
				setValues(this.intl.t('fs.oncall_schedule.shift.delegate_before_shift_start_time'), true, false);
			} else if (moment(this.overrideModel.overrideTo).isAfter(this.shiftEndDate)) {
				setValues(this.intl.t('fs.oncall_schedule.shift.delegate_after_shift_end_time'), false, true);
			} else if (moment(this.overrideModel.overrideFrom).isBefore(currentTime)) {
				setValues(this.intl.t('fs.oncall_schedule.shift.delegate_before_current_time'), true, false);
			} else if(moment(this.overrideModel.overrideFrom).isSame(this.overrideModel.overrideTo)) {
				setValues(this.intl.t('fs.oncall_schedule.shift.delegate_equal_start_end_time'), true, true);
			}
		return !this.errorMessage;
	}

		/**
			* To remove the existing shift event from the roster since its a local modifying action
			* of already overriden event (id = 0). After the existing shift event is removed from roster, the
			* modified overriden event can be pushed to the roster and preview api can be called
		*/
		editShiftEventFromRoster(rosterList, eventInfo) {
			rosterList.forEach((ros) => {
				if(ros.rosterType === this.args.roster) {
					ros.shiftEventOverrides = removeShiftEventFromRoster(ros, eventInfo, 'event_start_date_time', 'event_end_date_time');
				}
			});
		}

   //TODO: The Avatar URL fetching should be removed once handled inside in `<AppComponents::AvatarUser>`
    async updateAvatarUrl() {
        let imgURL = await this.agentsGroups.getAvatarUrl.perform(this.userModel.id);
        this.userModel.avatarUrl = imgURL;
    }

		roundTimeToNextHalfHour(time) {
			const roundedTime = moment(time);
			const minutes = roundedTime.minutes();

			if (minutes < 30) {
				roundedTime.minutes(30).seconds(0);
			} else {
				roundedTime.add(1, 'hour').startOf('hour');
			}

			return roundedTime.format(DATETIME_FORMAT);
		}

		@action
		async updateOverride(model, eventInfo, e) {
			e.preventDefault();
			if(!eventInfo.id && eventInfo.overridden && model.action === 'CREATE'){
				this.editShiftEventFromRoster(this.args.rosterList, eventInfo);
			}
			if(this.isValidDate)
				this.isValidDate = this.isValidDateRange();
			let { validations } = await model.validate();
			if (this.isValidDate && validations.isValid && model.hasDirtyAttributes) {
				this.disableSaveBtn = true;
				model.overrideFrom = convertTimeToUtc(model.overrideFrom, this.timezone);
				model.overrideTo = convertTimeToUtc(model.overrideTo, this.timezone);

				this.args.onOverride(model, this.args.roster);
			}
		}

    @action
    editEvent(eventInfo, type){
			this.overrideModel.action = !eventInfo.id ? 'CREATE' : type;
        this.edit = true;
    }

    @action
    cancelOverride(){
        this.edit = false;
        this.args.onHideModal();
    }

    @action
    deleteEvent(){
        this.overrideModel.action = "DESTROY";
				this.overrideModel.overrideFrom = convertTimeToUtc(this.overrideModel.overrideFrom, this.timezone);
				this.overrideModel.overrideTo = convertTimeToUtc(this.overrideModel.overrideTo, this.timezone);
        this.args.onDelete(this.overrideModel, this.args.roster);
    }

    @action
    updateAgent(selectedAgent){
        this.selectedAgent= {
            id: selectedAgent.id,
            displayName: selectedAgent.displayName
        }
        this.overrideModel.user = selectedAgent;
    }

    @action
    onUpdateTime(overrideModel,key,time){
			const overrideValue = time ? moment(time).format(DATETIME_FORMAT) : null;
      set(overrideModel, key, overrideValue);
			this.isValidDate = this.isValidDateRange();
    }

    @action
    getMeforUser(user) {
        if(user && user.product_user_id == this.currentUser.userId) return `(${this.intl.t('fs.common.me')})`;
    }
}
