import Component from '@glimmer/component';
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { SCHEDULE_FORM_SCHEMA, SCHEDULE_MIN_INTERVAL, VISIBLE_TILL_HINT_COMPONENT_PATH } from 'freshservice/constants/dashboard/announcement-widget';

export default class NewAnnouncementScheduleComponent extends Component {
	@service moment;
	@service currentUser;
	@service currentAccount;
	@service intl;

	isEditingAnnouncement = !this.model.isNew;

	fieldNameToHintComponentMap = {
		"visibleTill": VISIBLE_TILL_HINT_COMPONENT_PATH
	};

	formSchema = SCHEDULE_FORM_SCHEMA(this.currentAccount.accountDateFormat, this.currentUser.timeFormat === '24h', this.intl, this.moment);

	get model(){
		return this.args.model
	}

	get validations() {
		return this.model.validations;
	}

	get isActiveAnnouncement() {
		let { visibleFrom, visibleTill } = this.model;
		visibleFrom = this.moment.moment(visibleFrom);
		visibleTill = visibleTill && this.moment.moment(visibleTill);
		const now = this.moment.moment();
		return this.isEditingAnnouncement && visibleFrom.isSameOrBefore(now) && (!visibleTill || visibleTill.isAfter(now));
	}

	constructor() {
		super(...arguments);
		this.initDatePickers();
		this.args.updateCurrentDateTime();
	}

	getNextInterval(date) {
		let start = this.moment.moment(date);
		let remainder = SCHEDULE_MIN_INTERVAL - (start.minute() % SCHEDULE_MIN_INTERVAL);
		let nextInterval = this.moment.moment(start).add(remainder, "minutes");
		return nextInterval.locale('en').format('HH:mm');
	}

	initDatePickers() {
			if(!this.model.visibleFrom) {
					// init start date picker with current date and time
					set(this.model, 'visibleFrom', this.moment.moment().toISOString());
			}
			// init start date picker with current time next interval
			set(this.formSchema.fields[0], 'fieldOptions.firstOption', this.getNextInterval(this.moment.moment()));

			if (this.isActiveAnnouncement) {
				this.formSchema.fields[0].editable = false;
			}
	}

	isToday(value){
		return this.moment.moment().isSame(this.moment.moment(value), 'day')
	}

	isBeforeCurrentTime(value){
		return this.moment.moment(value).isBefore(this.moment.moment(), 'time')
	}

	@action
	onFormUpdate(model, property, value) {

		set(model, property, value);

		if(property==='visibleFrom'){
			let isSameDay = this.isToday(value);
			if(isSameDay && this.isBeforeCurrentTime(value)) {
					set(model, property, this.moment.moment().toISOString());
			}
			set(this.formSchema.fields[0], 'fieldOptions.firstOption', isSameDay ? this.getNextInterval(this.moment.moment()) : '00:00');
		}

		if(property==='visibleTill'){
			let isSameDay = this.isToday(value);
			let nextInterval;
			if(isSameDay && this.isBeforeCurrentTime(value)) {
				//setting nearest interval as the time if current date is chosen
				nextInterval = this.getNextInterval(this.moment.moment());
				const [hour, minute] = nextInterval.split(':');
				const timeConfig = {
					hour,
					minute,
					second: 0,
					millisecond: 0
				}

				set(model, property, this.moment.moment().set(timeConfig).toISOString());
			}
			set(this.formSchema.fields[1], 'fieldOptions.firstOption', isSameDay ? (nextInterval || this.getNextInterval(this.moment.moment())) : '00:00');
		}
	}

	@action
	onProceed() {
		this.args.updateCurrentDateTime(); //*Updating currentDateTime to re-compute schedule validations

		let hasError = true;
		if (this.validations.attrs.visibleFrom.isValid && this.validations.attrs.visibleTill.isValid) {
			hasError=false;
			this.args.goToNextTab();
		}

		this.args.updateSingleTabError('schedule', hasError);
	}
}
