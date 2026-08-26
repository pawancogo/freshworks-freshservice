
import Component from '@glimmer/component';
import { A } from '@ember/array';
import { next } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

import { jsonStringify } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/common/form-field-configs/default';
import {
	DEFAULT_AUDIENCE_CHOICES, TRIGGER_WS_FILTER_FIELD, TRIGGER_ADDITIONAL_FILTER_FIELDS, AUTOCOMPLETE_FIELD_CONFIG, FILTER_FIELD_TYPE_MAP,
	TRIGGER_EVENT_FIELD_TYPES, TRIGGER_EVENT_REPLY_FIELD_TYPES, DEFAULT_AGENT_GROUP_CHOICE, ANY_CHOICE, FIELD_TYPE_TO_OPERATORS_MAP, LIST_VIEW_CHECK_BOX_OPTIONS, LOCATION_FIELDS,
	AGENT_MANUALLY_ADD_SURVEY_OPTION, SUPPORTED_AUDIENCE_FIELDS, SUPPORTED_APPROVALS_STATUSES
} from 'freshservice/constants/triggers/form';

export default class ModuleTriggerFormConfigurationTransactionalComponent extends Component {
	@service intl;
	@service workspaces;
	@service currentUser;
	@service moduleFields;
	@service agentsGroups;
	@service currentAccount;
	@service('locations') locationsService;

	@tracked triggerFieldTypeDDChoices = [];
	@tracked triggerFromDDChoices = [];
	@tracked triggerToDDChoices = [];
	@tracked audienceDDChoices = [];
	@tracked selectedTriggerFrom = [];
	@tracked selectedTriggerTo = [];
	@tracked selectedTriggerFieldType = [];
	@tracked toDDIntiallyOpened = false;
	@tracked fromDDIntiallyOpened = false;
	@tracked filterFields = [];
	@tracked filterData = [];
	@tracked externalFormSubmitted = false;
	@tracked isIncompleteField = false;
	@tracked showEventField = true;

	module = this.args.module || 'ticket';
	isMultiWorkspaceMode = this.currentAccount.isMultiWorkspaceMode;
	fieldTypeToOperatorMap = FIELD_TYPE_TO_OPERATORS_MAP(this.intl);
	filterFieldTypeMap = FILTER_FIELD_TYPE_MAP(this.currentAccount);
	additionalFilterFieldsConfig = TRIGGER_ADDITIONAL_FILTER_FIELDS(this.intl, this.currentAccount);
	autoCompleteFieldsConfig = AUTOCOMPLETE_FIELD_CONFIG(this.currentAccount);
	triggerEventFieldTypes = TRIGGER_EVENT_FIELD_TYPES(this.currentAccount);
	defaultAudienceChoices = DEFAULT_AUDIENCE_CHOICES(this.currentAccount);
	privilegedWorkspaces = this.currentUser.userData?.privileged_workspaces?.['view_triggers']?.includes(GLOBAL_WORKSPACE_DISPLAY_ID)
		? this.workspaces.activeWorkspaces.map((ws) => +ws.id)
		: this.currentUser.userData?.privileged_workspaces?.['view_triggers'] || [];
	selectedWorkspaceId = this.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID ? this.privilegedWorkspaces : this.workspaceId;
	isEditTriggerPage = this.args.editTriggerPage;

	constructor() {
		super(...arguments);

		this.loadTriggerFormFields();
	}

	get workspaceId() {
		return +this.model.workspaceId || this.currentAccount.currentWorkspaceId;
	}

	get showFromDropdown() {
		return this.selectedTriggerFieldType.length && this.selectedTriggerFieldType[0].group === 1;
	}

	get showToDropdown() {
		return this.selectedTriggerFrom.length > 0;
	}

	get model() {
		return this.args.model;
	}

	get validations() {
		return this.model.validations
	}

	get showError() {
		return this.args.showError;
	}

	get hideAudienceField() {
		return this.model.event?.name === TRIGGER_EVENT_REPLY_FIELD_TYPES[0].value || this.model.event?.name === AGENT_MANUALLY_ADD_SURVEY_OPTION;
	}

	/**** Tasks ****/
	@(task(function* () {
		yield this.moduleFields.fetchModuleFields.perform(this.module, null, this.workspaceId);
	}).restartable())
	fetchFormFieldsTask;


	async loadTriggerFormFields() {
		await this.fetchFormFieldsTask.perform();
		await this.agentsGroups.taskInstance;	
		await this.locationsService.fetch();

		this.processTriggerEventFields();
		this.processConditionFormFields();
		this.processAudienceDDField();
		this.setTransactionalConfigData();
	}

	processTriggerEventFields() {
		let triggerEventFields = [];
		let fields = this.moduleFields[`${this.module}FormFields`];

		this.triggerEventFieldTypes.filter(field => field.visible).map(field => field.name).forEach((eventField) => {
			let fieldConfig = {}, choices = [], field = fields.find(f => f.name === eventField);

			if (field) {
				fieldConfig.text = ['cf_major_incident_type', 'agent'].includes(eventField)
					? this.intl.t('fs.surveys.event_changed.custom_event_updated', { custom_event: field.label })
					: this.intl.t('fs.surveys.event_changed.custom_event_changed', { custom_event: field.label });
			} else {
				fieldConfig.text = this.intl.t(`fs.surveys.event_changed.${eventField}`);
			}

			fieldConfig.value = eventField;
			fieldConfig.group = 1;

			switch (eventField) {
				case 'group': {

					let workspaceGroups = this.currentAccount.msp ? this.agentsGroups.getMappedAllGroups() : this.agentsGroups.getMappedAllGroupsByWorkspace(this.selectedWorkspaceId);
					if (workspaceGroups.length) {
						choices = A([translatePaths(DEFAULT_AGENT_GROUP_CHOICE, this.intl), ...workspaceGroups]);
					} else {
						choices = A([translatePaths(DEFAULT_AGENT_GROUP_CHOICE, this.intl)]);
					}
					break;
				}
				case 'agent': {
					let workspaceAgents = this.agentsGroups.getMappedAllAgentsByWorkspace(this.selectedWorkspaceId, true, false, true, null, true);
					if (workspaceAgents.length) {
						choices = A([translatePaths(DEFAULT_AGENT_GROUP_CHOICE, this.intl), ...workspaceAgents]);
					} else {
						choices = A([translatePaths(DEFAULT_AGENT_GROUP_CHOICE, this.intl)]);
					}
					break;
				}
				case 'approval_status': {
					choices = A([...translatePaths(SUPPORTED_APPROVALS_STATUSES, this.intl)]);
					break;
				}
				case 'cf_major_incident_type': {
					if (!field) { return; }

					if (field?.choices?.length) {
						choices = A([...field.choices]).map(choice => ({
							id: choice.value,
							label: choice.label
						}));
					}
					break;
				}
				default: {
					if (!field) { return; }

					if (field.choices.length) {
						choices = A([...field.choices]);
					}
					break;
				}
			}

			fieldConfig.choices = A(choices.map(({ id, label, value, skipEmptyValidation }) => ({
				text: value || label,
				value: id,
				skipEmptyValidation
			})));

			//Add Any choice 
			fieldConfig.choices.unshiftObject(translatePaths(ANY_CHOICE, this.intl));

			triggerEventFields.push(fieldConfig);
		});

		//Add Reply events
		triggerEventFields.push(...translatePaths(TRIGGER_EVENT_REPLY_FIELD_TYPES, this.intl));
		this.triggerFieldTypeDDChoices = triggerEventFields;
	}

	collectChoicesAtNestedLevel(fieldChoices, nestedFields) {
		// For a nested dropdown, we are gathering field options at each level to display as separate dropdown choices.
		function traverseNextLevelChoices(options, level, maxLevel, result, duplicateValues) {
			if (level > maxLevel) return;

			for (let option of options) {
				let nestedOptions = option.nested_options;

				if (!result[level]) {
					result[level] = [];
				}

				if (!duplicateValues[level]) {
					duplicateValues[level] = new Set();
				}

				if (!duplicateValues[level].has(option.value)) {
					duplicateValues[level].add(option.value);
					result[level].push({ id: option.value, name: option.label });
				}

				traverseNextLevelChoices(nestedOptions, level + 1, maxLevel, result, duplicateValues);
			}
		}

		const maxLevel = Math.max(...nestedFields.map(field => field.level));
		const result = {};
		const duplicateValues = {};

		for (let item of fieldChoices) {
			let nestedOptions = item.nested_options;
			traverseNextLevelChoices(nestedOptions, 2, maxLevel, result, duplicateValues);
		}

		return nestedFields.map(field => ({
			text: field.label,
			value: field.name,
			options: result[field.level] || [],
			operators: this.fieldTypeToOperatorMap['power-select-field'],
			group: 1
		}));
	}

	processConditionFormFields() {
		let fields = this.moduleFields[`${this.module}FormFields`];
		let conditionFields = [];

		fields.forEach((field) => {
			let fieldChoices = [], fieldConfig = {};
			fieldConfig.fieldType = field.fieldType || field.field_type;

			if (fieldConfig.fieldType in this.filterFieldTypeMap) {
				fieldConfig.text = field.label;
				fieldConfig.value = field.name;
				fieldConfig.group = 1;
				fieldChoices = field.choices || [];


				if(fieldConfig.fieldType === 'default_source') {
					fieldChoices = fieldChoices.filter(choice => choice.visible);
				}

				if(fieldConfig.fieldType === 'custom_checkbox') {
					fieldChoices = [...translatePaths(LIST_VIEW_CHECK_BOX_OPTIONS, this.intl)];
				}

				if (fieldConfig.fieldType === 'default_group') {
					let workspaceGroups = this.currentAccount.msp ? this.agentsGroups.getMappedAllGroups() : this.agentsGroups.getMappedAllGroupsByWorkspace(this.selectedWorkspaceId);
					if (workspaceGroups.length) {
						fieldChoices = A([...workspaceGroups]);
					}
				}

				if (fieldConfig.fieldType === 'default_agent') {
					let workspaceAgents = this.agentsGroups.getMappedAllAgentsByWorkspace(this.selectedWorkspaceId, true, false, true, null, true);
					if (workspaceAgents.length) {
						fieldChoices = A([...workspaceAgents]);
					}
				}

				if ((fieldConfig.fieldType === 'default_category' || fieldConfig.fieldType === 'nested_field')) {
					const nestedLevelFieldConfigs = this.collectChoicesAtNestedLevel(fieldChoices, field.nestedFields);
					nestedLevelFieldConfigs.forEach(config => conditionFields.push(config));
				}

				if (fieldConfig.fieldType === 'default_category' || fieldConfig.fieldType === 'nested_field' ||
					fieldConfig.fieldType === 'custom_dropdown' || fieldConfig.fieldType === 'custom_multi_select_dropdown') {
					if (fieldChoices) {
						fieldChoices = [...fieldChoices].map((choice) => ({
							id: choice.value,
							name: choice.label
						}));
					}
				}

				if (LOOKUP_DATA_SOURCE_MAP[field.lookupConfig?.data_source] === 'locations' || LOCATION_FIELDS.includes(fieldConfig.fieldType)) {
					fieldChoices = this.locationsService.choices;
				}

				if(fieldConfig.fieldType in this.autoCompleteFieldsConfig) {
					let autoCompleteFieldConfig = this.autoCompleteFieldsConfig[fieldConfig.fieldType];

					fieldConfig.link = autoCompleteFieldConfig.link;
				}

				if(fieldConfig.fieldType === 'custom_lookup' || fieldConfig.fieldType === 'custom_multi_lookup') {
					fieldConfig.link = field.lookupConfig?.link;
				}

				fieldConfig.options = fieldChoices.map((choice) => ({
					id: choice.id,
					name: choice.name || choice.value
				}));

				let fieldDomType = this.filterFieldTypeMap[fieldConfig.fieldType]
				fieldConfig.operators = this.fieldTypeToOperatorMap[fieldDomType];

				conditionFields.push(fieldConfig);
			}

		});

		this.additionalFilterFieldsConfig.forEach(field => {
			// Only process fields that are marked as visible
			if(field.visible) {
				let fieldConfig = field;
				fieldConfig.operators = fieldConfig.operators || this.fieldTypeToOperatorMap[fieldConfig.domType];
				conditionFields.push(fieldConfig);
			}
		});


		if (this.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
			let wsField = TRIGGER_WS_FILTER_FIELD(this.intl, this.currentAccount);
			if(wsField.domType === 'autocomplete') {
				wsField.operators = this.fieldTypeToOperatorMap[wsField.domType];
				wsField.link = this.autoCompleteFieldsConfig[wsField.fieldType].link;
			} else {
				wsField.options = this.workspaces.activeWorkspaces
				.filter(obj => (+obj.id !== GLOBAL_WORKSPACE_DISPLAY_ID && this.selectedWorkspaceId.includes(+obj.id)))
				.map(obj => {
					return { id: +obj.id, name: obj.name };
				});
			}
			conditionFields.push(wsField);
		}

		this.filterFields = conditionFields;
	}

	processAudienceDDField() {
		let fields = this.moduleFields[`${this.module}FormFields`];

		this.audienceDDChoices = fields.filter(field => SUPPORTED_AUDIENCE_FIELDS.includes(LOOKUP_DATA_SOURCE_MAP[field.lookupConfig?.data_source])).map(item => ({ id: item.name, name: item.label }));
		let defaultAudienceChoices = translatePaths(this.defaultAudienceChoices.filter(choice => choice.visible), this.intl);
		this.audienceDDChoices = [...defaultAudienceChoices, ...this.audienceDDChoices];
	}

	setTransactionalConfigData() {
		if(this.isEditTriggerPage) {
			this.prepareTriggerEventData();
			this.filterData = this.args.prepareConditionFilterData(this.filterFields);
		} else {
			this.model.audience = ['requester'];
		}
	}

	@action
	prepareTriggerEventData() {
		if (this.model.event && Object.entries(this.model.event).length) {
			this.showEventField = this.model.event.name !== AGENT_MANUALLY_ADD_SURVEY_OPTION;

			if (this.showEventField) {
				const selectedFieldType = this.triggerFieldTypeDDChoices.find(choice => choice.value === this.model.event.name);
				if(selectedFieldType) {
					this.selectedTriggerFieldType = [selectedFieldType];
				} else {
					this.model.event = {};
				}

				if ((this.model.event.from !== null && this.model.event.from !== undefined) && (this.model.event.to !== null && this.model.event.to !== undefined)) {
					const from = selectedFieldType.choices.find(choice => choice.value === this.model.event.from);
					const to = selectedFieldType.choices.find(choice => choice.value === this.model.event.to);

					//set to null, if the selected option are removed
					!from && (this.model.event.from = null);
					!to && (this.model.event.to = null);

					this.selectedTriggerFrom = from ? [from] : [];
					this.selectedTriggerTo = to ? [to] : [];
					this.triggerFromDDChoices = selectedFieldType.choices;
					this.triggerToDDChoices = this.triggerFromDDChoices.filter(choice => (choice.value === '--' || choice.value !== this.model.event.from));
				}
			}
		}
	}

	@action
	onTriggerFieldTypeChoiceUpdate(selectedChoiceValue) {
		this.selectedTriggerFieldType = [];

		const updatedEventFieldChoice = this.triggerFieldTypeDDChoices.find(choice => choice.value === selectedChoiceValue);
		next(() => {
			this.selectedTriggerFieldType = [updatedEventFieldChoice];
			this.model.event = {
				name: updatedEventFieldChoice.value
			};

			//for manual trigger event
			if(this.model.event.name === TRIGGER_EVENT_REPLY_FIELD_TYPES[0].value) {
				this.resetReminderAndRegulation();
			}
		});

		this.triggerFromDDChoices = updatedEventFieldChoice.choices;

		this.fromDDIntiallyOpened = true;
		this.selectedTriggerFrom = [];
		this.selectedTriggerTo = [];
	}

	@action
	onTriggerFromDDChoiceUpdate(selectedChoiceValue) {
		this.selectedTriggerFrom = [];
		const updatedFromValue = this.triggerFromDDChoices.find(choice => choice.value === selectedChoiceValue);

		next(() => {
			this.selectedTriggerFrom = [updatedFromValue];
			this.model.event = {
				...this.model.event,
				from: updatedFromValue.value,
				to: null
			};
		});

		this.triggerToDDChoices = this.triggerFromDDChoices.filter(choice => (choice.value  === '--' || choice.value !== selectedChoiceValue));

		this.fromDDIntiallyOpened = false;
		this.toDDIntiallyOpened = true;
		this.selectedTriggerTo = [];
	}

	@action
	onTriggerToDDChoiceUpdate(selectedChoiceValue) {
		const updatedToValue = this.triggerToDDChoices.find(choice => choice.value === selectedChoiceValue);
		this.selectedTriggerTo = [updatedToValue];
		this.model.event = {
			...this.model.event,
			to: updatedToValue.value,
		};
		this.fromDDIntiallyOpened = false;
		this.toDDIntiallyOpened = false;

		this.validateEventFormField();
	}

	@action
	onNextPage() {
		this.externalFormSubmitted = true;
		this.args.setErrorVisibility(true);
		this.validateEventFormField();
	}

	validateEventFormField() {
		const skipEmptyValidation = (skipEmptyValidation, id) => {
			return skipEmptyValidation ? id === '' : false;
		};

		const checkValidation = (modelValue, formValue) => {
			return isPresent(modelValue) || skipEmptyValidation(formValue?.[0]?.skipEmptyValidation, modelValue);
		}

		let validateNameField = this.model.event && this.model.event.name;

		this.isIncompleteField = this.selectedTriggerFieldType[0]?.group === 1 ?
			!(validateNameField
				&& checkValidation(this.model.event.from, this.selectedTriggerFrom)
				&& checkValidation(this.model.event.to, this.selectedTriggerTo)
			) : !validateNameField;
	}

	@action
	onConfigurationFormNext(fields) {
		this.filterData = fields;
		let appliedConditionFields = [];

		this.filterData.forEach(field => {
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
		
		
		const isAdditionalSettingsValid = this.args.validateAdditionalSettings?.();

		if (!this.isIncompleteField && this.validations.attrs.audience.isValid && isAdditionalSettingsValid) {
			this.args.setErrorVisibility(false);
			this.args.goToNextTab();
		}
	}

	@action
	toggleEventField(value) {
		this.showEventField = value;

		//reset event field selected choices when user toggles
		if (this.showEventField) {
			this.model.event = {};
		} else {
			this.model.event = { name: AGENT_MANUALLY_ADD_SURVEY_OPTION };
			this.selectedTriggerFieldType = [];
			this.selectedTriggerFrom = [];
			this.selectedTriggerTo = [];
			this.isIncompleteField = false;
			this.resetReminderAndRegulation();
		}
	}

	@action
	resetReminderAndRegulation() {
		this.model.reminderDays = [];
		this.model.regulate = {};
		this.args.resetSurveyRegulate?.();
		this.model.audience = ['requester'];
	}
}
