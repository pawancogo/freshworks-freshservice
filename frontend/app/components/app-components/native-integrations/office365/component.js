import Component from '@glimmer/component';
import moment from 'moment';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { OFFICE365 } from 'freshservice/constants/widgets-sidebar/common';

//After we migrate to V2 in BE we will remove the HOST names 
const FETCH_MEETING_URL = `{domain}/integrations/office_calendar/fetch_meeting?integrated_resource_id={id}`;
const SCHEDULE_TIMING_URL = `{domain}/integrations/office_calendar/schedule_meeting`;
const DEF_TIME_FORMAT = 'h:mm A';
const OFFICE_CALENDAR_URL = 'https://outlook.office.com/owa/?path=/calendar/view/Month';
const TICKET_MODULE_ID = 1;
export default class office365CalendarComponent extends Component {
	@service intl;
	@service fetch;
	@service nativeIntegration;
	@service flashMessages;
	@service currentAccount;
	@service v1Api;

	@tracked openOfficeCalendarMeetingSchedule = false;
	@tracked officeCalendarScheduleInfo = null;
	@tracked meetingTime = { start: null, end: null };
	@tracked office365AppConfig;

	officeCalendarUrl = OFFICE_CALENDAR_URL;

	constructor() {
		super(...arguments);
		this.getScheduledMeetings.perform();
	}

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get scheduleMeetingText() {
		const msg = this.args.mspContact ? 'schedule_meeting_with_msp' : 'schedule_meeting_with'
		return this.intl.t(`fs.native-integrations.office365.${msg}`);
	}

	get showOffice365Integration() {
		return this.officeCalendarScheduleInfo || !this.args.isReadOnly;
	}

	get isScheduleMeetingDisabled() {
		return !this.office365AppConfig.allow_schedule_meeting;
	}

	@task(function* () {
		let results = yield this.nativeIntegration.getIntegratedResourcesData(OFFICE365, TICKET_MODULE_ID, this.args.ticketDisplayId);
		let appInfo = results.widget_data.app_info;
		let integratedResources = appInfo.integrated_resources;
		if (integratedResources) {
			let url = this.intl.formatMessage(FETCH_MEETING_URL, { domain: this.v1Api.domain, id: integratedResources[0].id });
			let meetingSchedule = yield this.fetch.request(url, {}, true).then(res => res.json())
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				})
			meetingSchedule.response && this.setOfficeCalendarScheduleInfo(meetingSchedule.response);
		}
		this.office365AppConfig = appInfo.configs;
	}) getScheduledMeetings;

	@task(function* () {
		this.openOfficeCalendarMeetingSchedule = false; //Close the modal 
		const bodyParams = {
			requester: this.args.user.primaryEmail || this.args.user.email,
			ticket_id: this.args.ticketId,
			start_time: this.meetingTime.start,
			end_time: this.meetingTime.end
		}

		let url = this.intl.formatMessage(SCHEDULE_TIMING_URL, { domain: this.v1Api.domain });
		let meetingScheduled = yield this.fetch.request(url, {
			method: 'POST',
			body: bodyParams
		}, true).then(res => res.json())
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});

		if (meetingScheduled.response) {
			this.setOfficeCalendarScheduleInfo(meetingScheduled.response);
		} else if (meetingScheduled.error_type === 'missing_credential') {
			this.flashMessages.danger(meetingScheduled.error_message);
		} else if (meetingScheduled.error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}

	}).drop() scheduleMeeting;

	@action
	setOfficeCalendarScheduleInfo(meetingSchedule) {
		let scheduledDate = new Date(meetingSchedule.start.dateTime).toDateString();
		let startDateTime = moment(meetingSchedule.start.dateTime).format(DEF_TIME_FORMAT);
		let endDateTime = moment(meetingSchedule.end.dateTime).format(DEF_TIME_FORMAT);

		this.officeCalendarScheduleInfo = {
			requester: this.args.user.email,
			date: scheduledDate,
			startTime: startDateTime,
			endTime: endDateTime
		}
	}

	@action
	updateMeetingTime(startTime, endTime) {
		this.meetingTime = { start: startTime, end: endTime };
	}
}
