import Component from '@glimmer/component';

import EmberObject from '@ember/object';
import { action, set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { TRIGGER_TYPES, DEFAULT_REGULATE_COUNT, DEFAULT_EXPIRY_COUNT, DEFAULT_REMINDER_DAY, MSP_AUTOCOMPLETE_OPTIONS_PATH, MSP_WORKSPACE_FIELDS, MSP_AUTOCOMPLETE_SELECTED_ITEM_PATH, MSP_FIELDS_WITH_CLIENT_INFO } from 'freshservice/constants/triggers/form';
import { ALL_OR_ANY_OPTIONS } from 'freshservice/constants/advanced-view-query-form';
import { ADVANCED_FILTER_ROW_FIELDS } from 'freshservice/constants/ui-components/advanced-filter';

import { AGENT_MANUALLY_ADD_SURVEY_OPTION, TRIGGER_EVENT_REPLY_FIELD_TYPES } from 'freshservice/constants/triggers/form';
export default class ModuleTriggerFormConfigurationComponent extends Component {
	@service intl;
	@service currentAccount;

	@tracked showError = false;
	@tracked surveyRegulateEnabled = false;
	@tracked surveyExpiryLinkEnabled = false;
	allOrAnyOptions = ALL_OR_ANY_OPTIONS;

	constructor() {
		super(...arguments);

		this.setModelConfigurationData();
	}

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

	get model() {
		return this.args.model;
	}

	get validations() {
		return this.model.validations;
	}

	get showAddReminderLinkBtn() {
		return this.args.triggerEditable && this.model.reminderDays?.length < 3;
	}

	get isTransactionalTrigger() {
		return this.model.triggerType === TRIGGER_TYPES.transactional;
	}

	get disableEditAction() {
		return !this.args.triggerEditable;
	}

	get isAutoTriggerEvent() {
		return this.model.event?.name !== TRIGGER_EVENT_REPLY_FIELD_TYPES[0].value && this.model.event?.name !== AGENT_MANUALLY_ADD_SURVEY_OPTION;
	}

	@action
	getReminderLabel(key) {
		return this.intl.t(`fs.surveys.nth_reminder_day.${+key + 1}`)
	}

	@action
	setModelConfigurationData() {
		this.model.matchConditionType = this.allOrAnyOptions.find(entry => entry.id === (this.model.conditionData?.all?.length ? 'all' : 'any'));
		this.surveyExpiryLinkEnabled = !!this.model.surveyLinkExpiryInDays;
		this.surveyRegulateEnabled = Object.keys(this.model.regulate || {})?.length > 0;
	}

	updateFieldVal = (fieldVal, {surveyWorkspaceId, isWorkspaceField}) => {
		// This surveyWorkspaceId is only for view only mode of triggers in Client level
		// This is required since there is no direct way to pass this workspaceId to options selected component of AutoComplete
		fieldVal.surveyWorkspaceId = surveyWorkspaceId;

		// isWorkspaceField should be added for autocomplete field so that we can show appropriate workspace.state
		fieldVal.isWorkspaceField = isWorkspaceField;
	}

	setAutocompleteFieldComponents(fieldConfig) {
		if (
			this.currentAccount.msp &&
			MSP_FIELDS_WITH_CLIENT_INFO.includes(fieldConfig.conditionFieldType)
		) {
			fieldConfig.optionsComponent = MSP_AUTOCOMPLETE_OPTIONS_PATH;
			fieldConfig.selectedItemComponent = MSP_AUTOCOMPLETE_SELECTED_ITEM_PATH;
			if (fieldConfig.fieldVal){
				const surveyWorkspaceId = this.args.model?.workspaceId;
				const isWorkspaceField = MSP_WORKSPACE_FIELDS.includes(fieldConfig.fieldName);

				if (Array.isArray(fieldConfig.fieldVal)) {
					fieldConfig.fieldVal.forEach(val => this.updateFieldVal(val, {surveyWorkspaceId, isWorkspaceField}));
				} else {
					this.updateFieldVal(fieldConfig.fieldVal, {surveyWorkspaceId, isWorkspaceField});
				}
			}
		}
	}

	@action
	prepareConditionFilterData(filterFields) {
		let tempFilterData = [];

		if (this.model.conditionData && Object.entries(this.model.conditionData).length) {
			let fields = this.model.conditionData['any'] || this.model.conditionData['all'];

			fields.forEach(field => {
				let fieldConfig = {
					fieldName: field.name,
					conditionName: field.operator,
					fieldVal: field.value,
					isIncompleteField: false
				};

				const selectedField = filterFields.filter(f => f.value === field.name);
				const selectedFieldObj = selectedField?.[0];

				fieldConfig.selectedFieldChoice = selectedField;
				fieldConfig.selectedConditionChoice = selectedFieldObj?.operators.filter(op => op.value === field.operator);
				fieldConfig.conditionFieldType = fieldConfig.selectedConditionChoice?.[0]?.domType;

				//For power select field, if the selected option are deleted, we have to set field value to null, 
				if (fieldConfig.conditionFieldType === 'power-select-field' && !selectedFieldObj.options.find(opt => opt.id === field.value)) {
					fieldConfig.fieldVal = null;
				}

				this.setAutocompleteFieldComponents(fieldConfig);
				// if the field is deleted, we have to set field value to null
				if(!selectedField.length) {
					fieldConfig.fieldVal = null;
				}

				if(selectedFieldObj?.link) {
					fieldConfig.link = selectedFieldObj.link;
					fieldConfig.url = selectedFieldObj.link;
				}
				if(selectedFieldObj?.optionLabelPath) {
					fieldConfig.optionLabelPath = selectedFieldObj.optionLabelPath
				}

				tempFilterData.push(EmberObject.create(fieldConfig));
			});

		}
		return tempFilterData;
	}

	@action
	onFieldUpdate(field, index, type) {
		if (type === ADVANCED_FILTER_ROW_FIELDS.operator || type === ADVANCED_FILTER_ROW_FIELDS.rhs) {
			this.setAutocompleteFieldComponents(field);
		}
	}

	@action
	onMatchConditionChange(matchCondition) {
		set(this.model, 'matchConditionType', matchCondition);
	}

	@action
	onToggleRemainderCb() {
		if (this.model.reminderDays?.length) {
			this.model.reminderDays = [];
		} else {
			this.model.reminderDays = [DEFAULT_REMINDER_DAY];
		}
	}

	@action
	onToggleSurveyRegulateCb() {
		this.surveyRegulateEnabled = !this.surveyRegulateEnabled;

		if (this.surveyRegulateEnabled) {
			this.model.regulate = { count: DEFAULT_REGULATE_COUNT, expiry: DEFAULT_EXPIRY_COUNT };
		} else {
			this.model.regulate = {};
		}
	}

	@action
	onToggleDisableSurveyLinkCb() {
		this.surveyExpiryLinkEnabled = !this.surveyExpiryLinkEnabled;

		if (this.surveyExpiryLinkEnabled) {
			this.model.surveyLinkExpiryInDays = DEFAULT_EXPIRY_COUNT;
		} else {
			this.model.surveyLinkExpiryInDays = undefined;
		}
	}

	@action
	addNewReminder() {
		const lastIndex = this.model.reminderDays.length - 1;
		const lastReminderDay = this.model.reminderDays[lastIndex] + 3;

		this.model.reminderDays = [...this.model.reminderDays, lastReminderDay];
	}

	@action
	updateReminderDay(property, event) {
		const newReminderDays = [...this.model.reminderDays];
		newReminderDays[property] = +event.target.value;
		
		this.model.reminderDays = newReminderDays;
	}

	@action
	updateSurveyRegulation(model, property, value) {
		this.model.regulate = {
			...this.model.regulate,
			[property]: +value
		};
	}

	@action
	updateSurveyExpiryLink(model, property, value) {
		set(model, property, +value);
	}


	@action
	resetAdditionalSettings() {
		this.surveyRegulateEnabled = false;
		this.surveyExpiryLinkEnabled = false;
		this.setErrorVisibility(false);
	}

	@action
	resetSurveyRegulate() {
		this.surveyRegulateEnabled = false;
	}

	@action
	setErrorVisibility(isVisible) {
		this.showError = isVisible;
	}

	@action
	validateAdditionalSettings() {
		const reminderKeys = [0, 1, 2];
		const regulateKeys = ['count', 'expiry'];

		const isReminderDaysValid = reminderKeys.every(key => this.validations.attrs.reminderDays[key].isValid);
		const isRegulateValid = this.isTransactionalTrigger ? regulateKeys.every(key => this.validations.attrs.regulate[key].isValid) : true;
		const isSurveyLinkValid = this.validations.attrs.surveyLinkExpiryInDays.isValid;

		return isReminderDaysValid && isRegulateValid && isSurveyLinkValid;
	}

	@action
	checkRemainderFieldIsInvalid(key) {
		return this.showError && this.validations.attrs.reminderDays[key].isInvalid;
	}

	@action
	checkRegularFieldIsInvalid(key) {
		return this.showError && this.validations.attrs.regulate[key].isInvalid;
	}
		
	get checkSurveyLinkFieldIsInvalid() {
		return this.showError && this.validations.attrs.surveyLinkExpiryInDays.isInvalid;
	}

	@action
	reminderAttrValidationMsg(key) {
		return this.validations.attrs.reminderDays[key].messages;
	}
}
