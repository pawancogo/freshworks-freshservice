
import Component from '@glimmer/component';

import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
import { jsonStringify } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { helpdeskDateFormats, helpdeskTimeFormats } from 'freshservice/constants/date-time';
import {
	USER_FIELD_TYPE_MAP, SCHEDULED_AUDIENCE_CHOICES, FIELD_TYPE_TO_OPERATORS_MAP, LIST_VIEW_CHECK_BOX_OPTIONS,
	SCHEDULED_AUTOCOMPLETE_FIELD_CONFIG, SCHEDULED_EVENT_CHOICES, EVENT_FREQUENCY_CHOICES, SCHEDULE_END_TIMING_CHOICES,
	WEEKDAYS_CHOICES, WEEK_OCCURENCE_CHOICES, EXCLUDED_FILTER_FIELDS, USER_FIELDS_FETCH_URL, DEFAULT_MONTH_CONFIG, DAYS_OF_WEEK
} from 'freshservice/constants/triggers/form';

const TIME_INTERVAL = 30;
export default class ModuleTriggerFormConfigurationScheduledComponent extends Component {
	@service intl;
	@service fetch;
	@service moment;
	@service workspaces;
	@service flashMessages;
	@service currentAccount;
	@service dateTimeFormats;
	
	userFieldTypeMap = USER_FIELD_TYPE_MAP;
	autoCompleteFieldsConfig = SCHEDULED_AUTOCOMPLETE_FIELD_CONFIG;
	fieldTypeToOperatorMap = FIELD_TYPE_TO_OPERATORS_MAP(this.intl);
	accountDateFormat = helpdeskDateFormats[this.currentAccount.dateFormat];
	
	weekdayListChoices = translatePaths(WEEKDAYS_CHOICES, this.intl);
	weekOccurenceChoices = translatePaths(WEEK_OCCURENCE_CHOICES, this.intl);
	scheduleEventDDChoices = translatePaths(SCHEDULED_EVENT_CHOICES, this.intl);
	scheduleAudienceDDChoices = translatePaths(SCHEDULED_AUDIENCE_CHOICES, this.intl);
	scheduleEndTimingChoices =  translatePaths(SCHEDULE_END_TIMING_CHOICES, this.intl);
	scheduleEventfrequencyChoices =  translatePaths(EVENT_FREQUENCY_CHOICES, this.intl);

	@tracked userFormFields = [];
	@tracked userFilterData = [];
	@tracked selectedDayList = [];
	@tracked userFilterFields = []
	@tracked allDaysInCurrentMonth = [];
	@tracked externalFormSubmitted = false;
	@tracked externalFormReset = false;

	constructor() {
		super(...arguments);

		this.fetchUserFormFieldsTask.perform();
		this.allDaysInCurrentMonth = TimeUtil.generateAllDaysInMonth(this.moment, DEFAULT_MONTH_CONFIG);
		this.weekdayShortLabelChoices = translatePaths(WEEKDAYS_CHOICES, this.intl).map((item) => ({
			id: item.id,
			label: item.short_text_label,
			longTextLabel: item.label
		}));
	}

	setScheduleConfigData() {
		this.userFilterFields.length && this.setGroupConditionChoices(this.model.audience);
		this.userFilterData = this.args.prepareConditionFilterData(this.userFilterFields);
		if (this.model.schedule) {
			// Schedule Ends dropdown selected option can be set based on ends_after & end_date values.
			if (!this.model.schedule.ends_after && !this.model.schedule.end_date) {
				set(this.model, 'scheduleEnds', 'never');
			} else {
				const ends = this.model.schedule.ends_after ? 'after' : 'on';
				set(this.model, 'scheduleEnds', ends);
			}
			
			// Both month occurrence and week occurrence need to be displayed in the edit form. 
			// If the user selected month occurrence during creation, set the week occurrence based on the current day, and vice versa.
			if (this.model.schedule.week_occurrence) {
				const { monthNumber } = this.calculateWeekdayOccurrence();
				this.updateScheduleProperty(this.model.schedule, 'month_occurrence', monthNumber);
				set(this.model, 'monthOccurenceSelected', false);
			} else if (this.model.schedule.month_occurrence) {
				const { weekNumber, currentDayOfWeekName } = this.calculateWeekdayOccurrence();
				this.updateScheduleProperty(this.model.schedule, 'week_occurrence', weekNumber);
				this.updateScheduleProperty(this.model.schedule, 'day_list', currentDayOfWeekName);
				set(this.model, 'monthOccurenceSelected', true); 
			}

			this.selectedDayList = this.model.schedule.day_list;
		}
	}

	get workspaceId() {
		//While opening the edit trigger modal for global surveys in local workspace page, we use trigger workspace id instead of currentWorkspaceId.
		return +this.model.workspaceId || this.currentAccount.currentWorkspaceId;
	}

	get model() {
		return this.args.model;
	}

	get validations() {
		return this.model.validations;
	}

	get showError() {
		return this.args.showError;
	}

	get scheduleDateFieldOptions() {
		return {
			dateFormat: this.accountDateFormat,
			allowClear: false,
			minDate: this.moment.moment().add(-1, 'days')
		}
	}

	get scheduleTimeFieldOptions() {
		return {
			step: `00:${TIME_INTERVAL}`,
			twentyFourHrFormat: helpdeskTimeFormats[this.dateTimeFormats.currentUser.timeFormat],
			timeOnly: true
		}
	}

	get isScheduleEndInvalid() {
		return this.showError && (this.validations.attrs.schedule.ends_after.isInvalid || this.validations.attrs.schedule.end_date.isInvalid);
	}

	get scheduleEndErrorMessage() {
		if (this.validations.attrs.schedule.ends_after.isInvalid) {
			return this.validations.attrs.schedule.ends_after.messages;
		} else if (this.validations.attrs.schedule.end_date.isInvalid) {
			return this.validations.attrs.schedule.end_date.messages
		}

		return '';
	}

	@(task(function* () {
		const url = this.intl.formatMessage(USER_FIELDS_FETCH_URL, { ws_id: this.workspaceId });
		yield this.fetch.request(url)
			.then(formfield => {
				this.userFormFields = formfield[0].choices;
				this.processUserFormFields();
			}).catch(() => {
				this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));			
			});

		this.args.editTriggerPage && this.setScheduleConfigData();
	}).restartable())
	fetchUserFormFieldsTask;

	processUserFormFields() {
		let fields = this.userFormFields;
		let conditionFields = [];

		fields.forEach((field) => {
			let fieldChoices = {}, fieldConfig = {};
			fieldConfig.fieldType = field.fieldType || field.field_type;
			let fieldDomType = this.userFieldTypeMap[fieldConfig.fieldType];

			if (fieldConfig.fieldType in this.userFieldTypeMap) {
				fieldConfig.text = field.label;
				fieldConfig.value = field.name;
				fieldChoices = field.choices || {};
				fieldConfig.operators = this.fieldTypeToOperatorMap[fieldDomType];

				fieldConfig.options = Object.keys(fieldChoices).map(key => ({
					id: key,
					name: fieldChoices[key]
				}));

				if (fieldConfig.value in this.autoCompleteFieldsConfig) {
					let autoCompleteFieldConfig = this.autoCompleteFieldsConfig[fieldConfig.value];

					fieldConfig.link = autoCompleteFieldConfig.link;
					fieldConfig.fieldType = 'autocomplete';
					fieldConfig.operators = this.fieldTypeToOperatorMap[autoCompleteFieldConfig.operatorType];
				}

				if (fieldDomType === 'checkbox') {
					fieldConfig.options = [...translatePaths(LIST_VIEW_CHECK_BOX_OPTIONS, this.intl)];
				}

				if (EXCLUDED_FILTER_FIELDS.includes(field.name)) return;
				conditionFields.push(fieldConfig);
			}
		});

		this.userFilterFields = conditionFields;
	}

	configureRepeatSchedule(interval, frequency, triggerDate, monthOccurence, setDefaultTime, scheduleEnds) {
		this.model.schedule = {
			interval: interval,
			frequency: frequency,
			start_date: setDefaultTime ? triggerDate.hour(10).minute(0).second(0).utc().toISOString() : triggerDate.utc().toISOString(), // By default we set the start date to an current date and time to 10:00 AM
			schedule_time: setDefaultTime ? this.moment.moment().hour(10).minute(0).second(0).format() :this.moment.moment().format(),
			month_occurrence: monthOccurence,
		};

		set(this.model, 'scheduleEnds', scheduleEnds);
	}

	setMonthlyRepeatConfiguration(weekOccurence, monthOccurrence, dayList) {
		this.updateScheduleProperty(this.model.schedule, 'week_occurrence', weekOccurence);
		this.updateScheduleProperty(this.model.schedule, 'month_occurrence', monthOccurrence);
		this.updateScheduleProperty(this.model.schedule, 'day_list', dayList);
	}

	calculateWeekdayOccurrence() {
		const today = this.moment.moment();
		const currentDayOfWeek = today.day();
		const currentDayOfWeekName = DAYS_OF_WEEK[currentDayOfWeek];

		const firstDayOfMonth = today.clone().startOf('month');

		let firstOccurrence = firstDayOfMonth.clone().day(currentDayOfWeek);
		// If the first occurrence is in the previous month, add 7 days
		if (firstOccurrence.isBefore(firstDayOfMonth)) {
			firstOccurrence.add(7, 'days');
		}

		let weekNumber = Math.ceil(today.diff(firstOccurrence, 'days') / 7) + 1;
		let fifthOccurrence = firstOccurrence.clone().add(4, 'weeks');

		// Determine if the current week is the last occurrence
		if (fifthOccurrence.month() === today.month() && today.isSame(fifthOccurrence, 'day')) {
			weekNumber = 'last';
		}

		return {
			weekNumber: weekNumber.toString(),
			monthNumber: today.date().toString(),
			currentDayOfWeekName
		}
	}

	@action
	scheduleEventUpdate(model, property, value) {
		switch (value) {
			case 'custom': {
				const today = this.moment.moment();
				this.configureRepeatSchedule('30', 'days', today, undefined, false, 'never');
				break;
			}
			case 'month': {
				const nextMonthStart = this.moment.moment().add(1, 'month').startOf('month');
				this.configureRepeatSchedule('1', 'months', nextMonthStart, nextMonthStart.date().toString(), true);
				break;
			}
			case 'quarter': {
				const nextQuarterStart = this.moment.moment().add(1, 'quarter').startOf('quarter');
				this.configureRepeatSchedule('3', 'months', nextQuarterStart, nextQuarterStart.date().toString(), true);
				break;
			}
			case 'year': {
				const nextYearStart = this.moment.moment().add(1, 'year').startOf('year');
				this.configureRepeatSchedule('12', 'months', nextYearStart, nextYearStart.date().toString(), true);
				break;
			}
			default:
				break;
		}
	}

	@action
	scheduleEventFrequencyUpdate(model, property, value) {
		this.updateScheduleProperty(model, property, value);

		const today = this.moment.moment();
		const currentDayOfWeek = today.day();
		const currentDayOfWeekName = DAYS_OF_WEEK[currentDayOfWeek];
		// In certain scenarios, the standard assignment operator may not trigger Ember's reactivity system. Therefore, we utilize Ember.set() to ensure proper change detection
		set(this.model, 'monthOccurenceSelected', true); 


		if (value === 'weeks') {
			this.selectedDayList = [currentDayOfWeekName];
			this.setMonthlyRepeatConfiguration(undefined, undefined, this.selectedDayList);

		} else if (value === 'months') {
			const { weekNumber, monthNumber } = this.calculateWeekdayOccurrence();

			this.setMonthlyRepeatConfiguration(weekNumber, monthNumber, currentDayOfWeekName);
		} else {
			this.setMonthlyRepeatConfiguration(); //reset monthly configuration
		}
	}

	@action
	scheduleEventTimeUpdate(model, property, value) {
		const [hours, minutes] = value.split(':');

		const updatedDateTime = this.moment.moment().hour(hours).minute(minutes).second(0).format();
		this.updateScheduleProperty(model, property, updatedDateTime);
		this.updateScheduledDate(model, 'start_date', model.start_date);
		if (model.end_date) {
			this.updateScheduledDate(model, 'end_date', model.end_date);
		}
	}

	@action
	updateScheduleProperty(model, property, value) {
		this.model.schedule = {
			...this.model.schedule,
			[property]: value
		};
	}

	@action
	setGroupConditionChoices(audience) {
		// Set the group choices based on the audience selected. if the requester selected, we only show requester group choices.
		if (audience === 'users') {
			this.savedGroupField = this.userFilterFields.find(item => item.value === 'group_ids');
			this.userFilterFields = this.userFilterFields.filter(item => item.value !== 'group_ids');
		} else {
			let filteredGroups = this.userFormFields.find(item =>
				item.name === (audience === 'agents' ? 'group_ids' : 'requester_group_ids')
			)?.choices || [];
		
			let groupField = this.userFilterFields.find(item => item.value === 'group_ids');
			let groupFieldIndex = this.userFilterFields.findIndex(item => item.value === 'group_ids')

			if (groupField) {
				groupField.options = Object.keys(filteredGroups).map(key => ({
					id: key,
					name: filteredGroups[key]
				}));

				set(this.userFilterFields, groupFieldIndex, groupField);
			} else if (this.savedGroupField) {
				// If the group field doesn't exist but we have a saved one, restore it
				this.savedGroupField.options = Object.keys(filteredGroups).map(key => ({
					id: key,
					name: filteredGroups[key]
				}));
				this.userFilterFields.push(this.savedGroupField);
				this.savedGroupField = null; // Clear the saved field after restoring
			}
		}
	}

	@action
	scheduleEndTimingUpdate(model, property, value) {
		set(model, property, value);

		//clear end_date & end_after values based on ends dropdown option
		if (value === 'after') {
			this.updateScheduleProperty(this.model.schedule, 'end_date', undefined);
		} else if (value === 'on') {
			this.updateScheduleProperty(this.model.schedule, 'ends_after', undefined);
		} else {
			this.updateScheduleProperty(this.model.schedule, 'end_date', undefined);
			this.updateScheduleProperty(this.model.schedule, 'ends_after', undefined);
		}
	}

	@action
	scheduleAudienceUpdate(model, property, value) {
		set(model, property, value);

		if (this.userFilterFields.length) {
			this.setGroupConditionChoices(value);
			this.externalFormReset = !this.externalFormReset;
		}
	}

	@action
	updateScheduledDate(model, property, value) {
		const scheduledTime = this.moment.moment(this.model.schedule.schedule_time);
		const scheduledDate = this.moment.moment(value).hour(scheduledTime.hour()).minute(scheduledTime.minute()).second(scheduledTime.second());
		this.updateScheduleProperty(model, property, scheduledDate.utc().toISOString());
	}

	@action
	checkDayIsSelected(day) {
		return this.selectedDayList.includes(day);
	}

	@action
	updateDaylist(day) {
		if (this.checkDayIsSelected(day)) {
			this.selectedDayList = this.selectedDayList.filter(item => item !== day);
		} else {
			this.selectedDayList = [...this.selectedDayList, day]; 
		}

		this.updateScheduleProperty(this.model.schedule, 'day_list', this.selectedDayList);
	}

	@action
	onNextPage() {
		this.externalFormSubmitted = true;
		this.args.setErrorVisibility(true);
	}

	@action
	onConfigurationFormNext(fields) {
		this.userFilterData = fields;
		let appliedConditionFields = [];

		this.userFilterData.forEach(field => {
			appliedConditionFields.push({
				'name': field.fieldName,
				'operator': field.conditionName,
				'value': field.fieldVal
			})
		});

		if (appliedConditionFields.length) {
			let appliedConditionFieldHash = {
				[this.model.matchConditionType.id]: appliedConditionFields
			}
		
			if (jsonStringify(appliedConditionFieldHash) !== jsonStringify(this.model.conditionData)) {
				this.model.conditionData = appliedConditionFieldHash;
			}
		} else {
			this.model.conditionData = {};
		}
		
		this.validateScheduleFields();
	}

	@action
	computeScheduleAttrIsInvalid(key) {
		return this.showError && this.validations.attrs['schedule'][key].isInvalid;
	}

	@action
	validateScheduleFields() {
		const validationKeys = ['event', 'audience'];
		const validationNestedKeys = ['start_date', 'day_list', 'interval', 'ends_after', 'end_date'];
		const isAdditionalSettingsValid = this.args.validateAdditionalSettings?.();

		if (validationKeys.every(key => this.validations.attrs[key].isValid) &&
			validationNestedKeys.every(key => this.validations.attrs['schedule'][key].isValid) &&
			isAdditionalSettingsValid) {
			this.args.setErrorVisibility(false);
			this.args.goToNextTab();
		}
	}
}
