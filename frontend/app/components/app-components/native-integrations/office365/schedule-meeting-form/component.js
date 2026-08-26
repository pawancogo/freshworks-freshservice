import Component from '@glimmer/component';
import EmberObject from '@ember/object';
import moment from 'moment';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { A } from '@ember/array';

const TIME_INTERVAL = 30;
const INITIAL_TIME = '00:00';
const DEF_TIME_FORMAT = 'h:mm A';
const MEETING_TIMING_URL = `{domain}/integrations/office_calendar/meeting_timings`;

export default class office365CalendarScheduleMeetingFormComponent extends Component {
	@service intl;
	@service currentAccount;
	@service fetch;
	@service flashMessages;
	@service v1Api;
	@service moment;

	@tracked officeCalendarObj = null;
	@tracked meetingStartTime = this.args.meetingTime.start;
	@tracked meetingEndTime = this.args.meetingTime.end;

	@tracked meetingTimings = A([]);
	@tracked isViewMoreLinkClicked = false;
	@tracked startTimeFieldOptions = {
		firstOption: INITIAL_TIME,
		lastOption: INITIAL_TIME,
		step: `00:${TIME_INTERVAL}`,
		twentyFourHrFormat: false,
		timeOnly: true
	};

	@tracked endTimeFieldOptions = {
		firstOption: INITIAL_TIME,
		lastOption: INITIAL_TIME,
		step: `00:${TIME_INTERVAL}`,
		twentyFourHrFormat: false,
		timeOnly: true
	};

	currentDate = this.moment.moment().toDate();
	accountDateFormat = this.currentAccount.accountDateFormat;
	queryParams = {
		ticket_id: this.args.ticketId,
		requester: this.args.user.email
	};

	constructor() {
		super(...arguments);
		this.initCalendarObj();
		this.fetchMeetingTimings.perform();
	}

	get noTimesAvailableMessage() {
		const msg = this.args.mspContact ? 'no_time_available_msp' : 'no_time_available'
		return this.intl.t(`fs.native-integrations.office365.${msg}`);
	}

	get dateFieldOptions() {
		return {
			dateFormat: this.accountDateFormat,
			allowClear: false,
			minDate: this.moment.moment().add(-1, 'days')
		}
	}

	get showMeetingTimings() {
		return this.isViewMoreLinkClicked ? this.meetingTimings : this.meetingTimings.slice(0, 15)
	}

	initCalendarObj() {
		this.officeCalendarObj =  EmberObject.create({ scheduleDate: this.currentDate, meetingStartTime: "", meetingEndTime: "" });

		this.setMeetingStartEndTime();
		this.setTimeFieldFirstOption(this.meetingStartTime, this.meetingEndTime);
	}

	setMeetingStartEndTime(startTime = null) {
		let meetingTime = startTime ? startTime : this.roundToNearest30Min();

		this.meetingStartTime = this.moment.moment(meetingTime).set({ s: 0, ms: 0 }).toDate();
		this.meetingEndTime = this.moment.moment(this.meetingStartTime).set({
			m: this.meetingStartTime.getMinutes() + 30,
			s: 0,
			ms: 0
		}).toDate();

		this.args.updateMeetingTime(this.meetingStartTime, this.meetingEndTime);
	}

	setTimeFieldFirstOption(startTime = null, endTime = null) {
		let startTimeOption = startTime ? this.getHoursAndMinutes(startTime) : INITIAL_TIME;
		let endTimeOption = endTime ? this.getHoursAndMinutes(endTime) : INITIAL_TIME;

		set(this.startTimeFieldOptions, 'firstOption', startTimeOption);
		set(this.endTimeFieldOptions, 'firstOption', endTimeOption);
	}

	roundToNearest30Min() {
		const minutes = 30;
		const ms = 1000 * 60 * minutes;
		return Math.ceil(this.currentDate.getTime() / ms) * ms;
	}

	//Convert 12:30 to Specific Date Object 
	getDateTimeFormat(time, date) {
		let formattedTime = this.moment.moment(time, [DEF_TIME_FORMAT]).toDate();
		return this.moment.moment(date).set({ h: formattedTime.getHours(), m: formattedTime.getMinutes(), s: 0 }).toDate();
	}

	//Convert Date Object to 12:30  
	getHoursAndMinutes(formattedDate) {
		let date = new Date(formattedDate);
		return `${date.getHours()}:${date.getMinutes()}`;
	}

	//Convert Date Object to 12:30 with AM or PM
	getMeetingSlotDateTime(dateTime) {
		return moment(new Date(dateTime)).format(DEF_TIME_FORMAT);
	}

	@action
	highlightMeetingTime(meetingSlot) {
		return (new Date(meetingSlot.start).getTime() === this.meetingStartTime.getTime() &&
			new Date(meetingSlot.end).getTime() === this.meetingEndTime.getTime())
	}

	@action
	selectMeetingSlot(meetingSlot) {
		let startTime = new Date(meetingSlot.start);
		this.setMeetingStartEndTime(startTime);
	}

	@action
	toggleViewLink() {
		this.isViewMoreLinkClicked = !this.isViewMoreLinkClicked
	}

	@task(function* () {
		let results = [];
		this.meetingTimings = A([]);

		const qParams = new URLSearchParams(this.queryParams).toString();
		const meetingTimingUrl = this.intl.formatMessage(MEETING_TIMING_URL, { domain: this.v1Api.domain });
		const url = `${meetingTimingUrl}?${qParams}`;
		results = yield this.fetch.request(url, {}, true).then(res => res.json())
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});

		if (results.response?.meetingTimeSuggestions) {
			results.response.meetingTimeSuggestions.forEach((item) => {
				this.meetingTimings.push({
					start: item.meetingTimeSlot.start.dateTime,
					end: item.meetingTimeSlot.end.dateTime,
					startTime: this.getMeetingSlotDateTime(item.meetingTimeSlot.start.dateTime),
					endTime: this.getMeetingSlotDateTime(item.meetingTimeSlot.end.dateTime)
				})
			})
		} else if(results.error_type === 'missing_credential') {
			this.flashMessages.danger(results.error_message);
		}
		
	}).drop() fetchMeetingTimings;

	@action
	onDateFieldChange(dateObj) {
		let startTime = this.getDateTimeFormat(this.meetingStartTime, dateObj.scheduleDate);
		this.queryParams.date = startTime.toDateString();
		this.fetchMeetingTimings.perform();

		if (this.currentDate.toDateString() === startTime.toDateString()) {
			this.setMeetingStartEndTime();
			this.setTimeFieldFirstOption(this.meetingStartTime, this.meetingEndTime);
		} else {
			this.setMeetingStartEndTime(startTime);
			this.setTimeFieldFirstOption();
		}
	}

	@action
	timePickerUpdate(type, time) {
		if (type == 'start') {
			let startTime = this.getDateTimeFormat(time.meetingStartTime, this.officeCalendarObj.scheduleDate);
			this.setMeetingStartEndTime(startTime);
			set(this.endTimeFieldOptions, 'firstOption', this.getHoursAndMinutes(this.meetingEndTime));
		} else {
			this.meetingEndTime = this.getDateTimeFormat(time.meetingEndTime, this.officeCalendarObj.scheduleDate);
			this.args.updateMeetingTime(this.meetingStartTime, this.meetingEndTime);
		}
	}
}
