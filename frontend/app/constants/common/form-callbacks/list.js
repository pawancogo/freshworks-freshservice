import { A } from '@ember/array';
import {
	DEFAULT_FIELDS_MAP,
	DEFAULT_STATUS_CHOICES,
	DEFAULT_AGENT_CHOICES,
	DEFAULT_GROUP_CHOICES,
	FIELD_ORDER,
	TASK_CUSTOM_FIELDS_MAP,
	TASK_PARENT_PROPERTIES,
	EMPLOYEE_JOURNEY_MODULES,
	DATE_CHOICES
} from 'freshservice/constants/module-view';
import { LOOKUP_DATA_SOURCE_MAP, REQUESTER_AUTOCOMPLETE_FIELD_MAP, WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { PLANNED_DATE_FIELDS } from 'freshservice/constants/workload';
import { LIST_VIEW_CHECK_BOX_OPTIONS, PCR_DATE_FIELD_CHOICES, CUSTOM_DATE_FIELDS, CUSTOM_DATE_OPERATORS, CUSTOM_DROPDOWN_UNASSIGNED, getCustomLookupUnassigned, getCustomDropdownLocationUnassigned, TICKET_ARCHIVED_VIEW_CREATE_AT_OPTIONS } from 'freshservice/constants/filter-fields-options';
import { pluralize } from 'ember-inflector';

import { checkIfDOMVisibleOnScreen } from 'freshservice/utils/dom-utils';
import { excludeBusinessAgents, getAutocompleteSearchUrl } from 'freshservice/utils/workspace';

import ENV from 'freshservice/config/environment';
import BrowserUtils from 'freshservice/utils/browser-utils';
import translatePaths from 'freshservice/utils/translate-path-value';
import { getMinDate, getMaxDate } from 'freshservice/constants/date-time';
import { SR_TYPES } from 'freshservice/constants/ticket';
import { NUMBER_FILTER_FIELD_CONFIG } from 'freshservice/constants/assets/asset-filter-view';
import { convertChoiceIdToString, deepCloneNestedObject } from 'freshservice/utils/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID, FILTER_FIELDS_TO_SHOW_WORKSPACE_NAME } from 'freshservice/constants/workspace/common';
import { BUSINESS_AGENT_RESTRICTED_MODULES } from 'freshservice/constants/modules';
import { isWorkspaceMultiSelect, getMultiSelectWorkspaceFormSchema } from 'freshservice/utils/module-view';
import { updateAutoCompleteFieldLinkWithWorkspaceId } from 'freshservice/utils/form-field-utils/autocomplete-field-config';

const PCRModules = ['problem', 'change', 'release'];
function calculatePosition(trigger) {
	let pageSidebar = document.querySelector('.page-sidebar');
  let dropdown = document.getElementById(trigger.getAttribute('aria-owns'));
  let isSafari = BrowserUtils.isCurrentBrowser('Safari');
  let wrapper = isSafari ? '.fieldset-wrapper' : '.module-view-query-form-wrapper';

  if(dropdown) {
    if((window.innerHeight - trigger.getBoundingClientRect().top) < 400) {
      dropdown.style.top = null;
      dropdown.style.bottom = `${window.innerHeight - trigger.getBoundingClientRect().top + 16}px`;
    } else {
      dropdown.style.bottom = null;
      dropdown.style.top = `${trigger.getBoundingClientRect().top + 32}px`;
    }
  }
  document.querySelector(wrapper).classList.add('calendar-open');
  !isSafari && pageSidebar && pageSidebar.classList.add('calendar-open');
}

function calendarToggle(isOpen = false) {
  let bannerHeight = 0;
  let isSafari = BrowserUtils.isCurrentBrowser('Safari');
  // safari issue https://bugs.webkit.org/show_bug.cgi?id=160953 and suggested hack wont work
  let wrapperClass = isSafari ? '.fieldset-wrapper' : '.module-view-query-form-wrapper';
  let banner = document.querySelector('.dynamic-banner-container');
  let wrapper = document.querySelector(wrapperClass);
  let pageSidebar = document.querySelector('.page-sidebar');

  if(banner && checkIfDOMVisibleOnScreen(banner)) {
    banner = banner.getBoundingClientRect();
    bannerHeight = banner.height;
  }

  if(isOpen) {
    wrapper.setAttribute('data-scroll-top', wrapper.scrollTop);
    wrapper && wrapper.classList.add('calendar-open');
    !isSafari && pageSidebar && pageSidebar.classList.add('calendar-open');
  }

  let top = -1 * (wrapper.scrollTop - (65 + bannerHeight));

  wrapper.style.top = isOpen ? `${top}px` : null;
  wrapper.style.height = isOpen ? 'auto' : null;

  if(!isOpen) {
    wrapper.scrollTop = wrapper.getAttribute('data-scroll-top') || null;
    wrapper && wrapper.classList.remove('calendar-open');
    pageSidebar && pageSidebar.classList.remove('calendar-open');
  }
}

function dateFieldConfig(fieldConfig, currentUser, intl) {
	fieldConfig.placeholder = intl.t('fs.form.select_time_period');
	fieldConfig.fieldOptions.allowClear = false;
	fieldConfig.fields[0].fieldOptions = {
		...fieldConfig.fields[0].fieldOptions,
		calculatePosition,
		calendarToggle,
		positionClass: 'repositionfor-sidebar',
		minDate: getMinDate(2011),
		maxDate: getMaxDate(),
		defaultValue: {
			from: currentUser.moment.moment().subtract(1, 'months').startOf('day').locale('en').toISOString(),
			to: currentUser.moment.moment().startOf('day').locale('en').toISOString()
		}
	}
	return fieldConfig;
}

function allAgentsFieldConfig(fieldConfig, agentsGroups, intl, currentUser) {
	if(agentsGroups.agents.length) {
		let agentList = agentsGroups.getMappedAllAgents();

		fieldConfig.getChoices = A([...translatePaths(DEFAULT_AGENT_CHOICES, intl), ...agentList]);
	} else {
		fieldConfig.getChoices = A([...translatePaths(DEFAULT_AGENT_CHOICES, intl)]);
	}

	if(fieldConfig.getChoices.length) {
		fieldConfig.getChoices.map((choice) => {
			if(choice.id === +currentUser.userId) {
				choice.value = `${choice.value} (${intl.t('fs.common.me')})`;
			}

			if(choice.deleted) {
				choice.value = `${choice.value} (${intl.t('fs.common.deactivated')})`;
			}
		});
	}
	return fieldConfig;
}

function getCustomNumberFilterFieldConfig(options, field, intl, fieldMap, currentAccount, locationsService) {
	const fieldConfig =  deepCloneNestedObject(translatePaths(NUMBER_FILTER_FIELD_CONFIG, intl));
	fieldConfig.name = field.name;
	fieldConfig.fields = fieldConfig.fields.map(subField => {
		const subFieldConfig = fieldMap[subField.fieldType](field, intl, {
			disableCamelize: true,
			...options,
			optionLabelPath: 'label',
			optionValuePath: 'value'
		}, currentAccount, null, locationsService);
		if(subField.fieldType === DEFAULT_FIELDS_MAP.custom_dropdown_single) {
			subFieldConfig.getChoices = subField.choices;
			subFieldConfig.name = field.name + '_operator';
		} else {
			subFieldConfig.name = field.name;
		}
		subFieldConfig.label = field.label;
		return subFieldConfig;
	});
	return fieldConfig;
}

const FORM_CALLBACKS = {
	commonList: (options, fields, intl, fieldMap, currentAccount, currentUser, agentsGroups, locationsService) => {
		let formSchema = A([]),
				orderedFormSchema = [],
				showNewFilters = (options.module === 'ticket') || (options.module === 'asset'),
				fieldOrder = FIELD_ORDER,
				selectedFields = options['selectedFields'] || A([]),
				showUnassignedFilter = ['ticket', 'change'].includes(options.module),
				modifyCreatedAtChoices = options.module === 'ticket' && options.selectedView === 'archived_tickets',
				shouldRestrictBusinessAgents = BUSINESS_AGENT_RESTRICTED_MODULES.includes(options.module);

		fields.map(field => {
			let fieldConfig;

			if(field.fieldType in DEFAULT_FIELDS_MAP) {
				if(field.fieldType === 'custom_checkbox' && !showNewFilters) return;

				//TODO: FS-129510 : Bring parity for Problem fields with ticket filter fields post ember problem complete migration. Currently maintaining parity with Problem legacy
				if(field.fieldType === 'custom_date' && !showNewFilters && !PCRModules.includes(options.module)) return;

				if(PCRModules.includes(options.module) && field.fieldType === 'default_due_by') return;

				let fieldType = DEFAULT_FIELDS_MAP[field.fieldType];

				// change type before getting field config based on certain parameters
				if(field.fieldType === 'default_department' && currentAccount.hasFeature('department_search')) fieldType = 'auto-complete';

				if(showUnassignedFilter && (field.fieldType === 'default_category' || field.fieldType === 'nested_field')){
					options.unassignedFilter = true;
				}

				// get field config
				fieldConfig = fieldMap[fieldType]?.(field, intl, {
					disableCamelize: true,
					...options,
					...field.labelOptions
				}, currentAccount, null, locationsService);

				/*
					API is expected to send three kinds of atrributes

					id: Number|String (form-serv finds dependent choices by id internally)
					label: String (translated label)
					value: String (required by API for filtering entities)
				*/

				// override custom fields (currently only dropdown, single select lookup are supported in list page)
				if(field.fieldType.includes('custom') && !field.lookupConfig && !['custom_date', 'custom_number_filter_field'].includes(field.fieldType)) {
					fieldConfig.optionLabelPath = 'label';
					fieldConfig.optionValuePath = 'value';
				}

				if(field.name === 'created_at' && modifyCreatedAtChoices) {
					fieldConfig.getChoices = A([...TICKET_ARCHIVED_VIEW_CREATE_AT_OPTIONS(intl)]);
				}

				if (field.fieldType === 'default_change_window') {
					if (options.changesService) {
						fieldConfig.getChoices = A([...options.changesService.maintenanceWindows]);
						if (showUnassignedFilter) {
							fieldConfig.getChoices = [getCustomLookupUnassigned(intl), ...fieldConfig.getChoices];
						}
					}
					fieldConfig.optionLabelPath = 'name';
					fieldConfig.searchEnabled = true;
					fieldConfig.fieldOptions = {
						allowClear: true,
						optionsComponent: 'ui-components/dropdown/options-component/change-window'
					}
				}
				// override entity type
				if(field.fieldType === 'default_ticket_type') {
					fieldConfig.optionValuePath = 'value';
					fieldConfig.optionLabelPath = 'label';

					fieldConfig.getChoices.forEach(choice => {
						if(choice.value === 'Incident') {
							choice.label = intl.moduleName('incident', { capital: true });
						} else if(choice.value === 'Service Request') {
							choice.label = intl.moduleName('service_request', { capital: true });
						} else if(choice.value === 'Major Incident') {
							choice.label = intl.moduleName('major_incident', { capital: true });
						} else if(choice.value === 'Alert') {
							choice.label = intl.t('fs.modules.alert');
						} else if(SR_TYPES.includes(choice.value)) {
							choice.label = intl.t(`fs.modules.${choice.value}`);
						}
					});
				}

				if (field.fieldType === 'default_tags') fieldConfig.fieldOptions.hasDefaultChoices = true;

				if(field.name === 'agent') {
					if(agentsGroups.selectedWorkspaceId){ // display workspace specific agents
						let workspaceAgents = agentsGroups.getMappedAllAgentsByWorkspace(agentsGroups.selectedWorkspaceId, true, false, true, null, true, options.shouldIncludeAgentsByPrivilegedWorkspaces);
							if(shouldRestrictBusinessAgents) { //restrict business agents
								workspaceAgents = excludeBusinessAgents(workspaceAgents);
							}
						if(workspaceAgents.length) {
							fieldConfig.getChoices = A([...translatePaths(DEFAULT_AGENT_CHOICES, intl), ...workspaceAgents]);
						} else {
							fieldConfig.getChoices = A([...translatePaths(DEFAULT_AGENT_CHOICES, intl)]);
						}
					}
					else{
						if(agentsGroups.agents.length) {
							let agentList = agentsGroups.getMappedAllAgents();
							if(shouldRestrictBusinessAgents) { //restrict business agents
								agentList = excludeBusinessAgents(agentList);
							}

							fieldConfig.getChoices = A([...translatePaths(DEFAULT_AGENT_CHOICES, intl), ...agentList]);
						} else {
							fieldConfig.getChoices = A([...translatePaths(DEFAULT_AGENT_CHOICES, intl)]);
						}
					}
					// append me, deactivated at runtime using custom options list component
					if(fieldConfig.getChoices.length) {
						fieldConfig.getChoices.map((choice) => {
							if(choice.id === +currentUser.userId) {
								choice.value = `${choice.value} (${intl.t('fs.common.me')})`;
							}

							if(choice.deleted) {
								choice.value = `${choice.value} (${intl.t('fs.common.deactivated')})`;
							}
						});
					}
					if(field.name === 'agent') {
						fieldConfig.label = intl.moduleName('agent', { capital: true, plural: true });
					}
				}

				if(field.name === 'group') {
					if(agentsGroups.selectedWorkspaceId){ // disply workspace specific groups
						let workspaceGroups = agentsGroups.getMappedAllGroupsByWorkspace(agentsGroups.selectedWorkspaceId);
						if(workspaceGroups.length) {
							fieldConfig.getChoices = A([...translatePaths(DEFAULT_GROUP_CHOICES, intl), ...workspaceGroups]);
						} else {
							fieldConfig.getChoices = A([...translatePaths(DEFAULT_GROUP_CHOICES, intl)]);
						}
					}
					else{
						if(agentsGroups.groups.length) {
							fieldConfig.getChoices = A([...translatePaths(DEFAULT_GROUP_CHOICES, intl), ...agentsGroups.getMappedAllGroups()]);
						} else {
							fieldConfig.getChoices = A([...translatePaths(DEFAULT_GROUP_CHOICES, intl)]);
						}
					}
					// Can't override en key as `fs.common.groups` is used "groups" in other places of MSP
					fieldConfig.label = currentAccount.msp ? intl.t('fs.common.agent_groups') : intl.t('fs.common.groups');
				}

				if(field.name === 'requester' || field.name === 'requester_id') {
					fieldConfig.placeholder = intl.t('fs.common.requester_name_or_email');
					fieldConfig.link = getAutocompleteSearchUrl({ workspaceId: options.workspaceId, module: options.module, path: 'search/autocomplete/requesters?all_users=true', setHost: true, currentAccount });
					fieldConfig.fieldOptions.optionsComponent = REQUESTER_AUTOCOMPLETE_FIELD_MAP;

					if(field.name === 'requester') {
						fieldConfig.label = intl.t(`fs.modules.${(ENV.APP.mspEnabled || currentAccount.msp) && 'Contacts' || 'Requesters'}`);
					}
				}

				if(field.name === 'created_by') {
					fieldConfig.placeholder = intl.t('fs.common.requester_name_or_email');
					fieldConfig.link = getAutocompleteSearchUrl({ workspaceId: options.workspaceId, module: options.module, path: 'search/autocomplete/requesters?all_users=true', setHost: true, currentAccount });
					fieldConfig.label = intl.t('fs.common.created_by');
					fieldConfig.fieldOptions.optionsComponent = REQUESTER_AUTOCOMPLETE_FIELD_MAP;
				}

				if(field.name === 'department') {
					fieldConfig.label = ENV.APP.mspEnabled ? intl.t('fs.modules.Companies') : intl.t('fs.modules.Departments');
					if(currentAccount.hasFeature('department_search')) {
						fieldConfig.fieldOptions = { multiple: true, creatable: false };
						if (showUnassignedFilter) {
							//	Adding "(empty)" option when department is rendered as autocomplete
							fieldConfig.fieldOptions.beforeOptionsComponent = 'ui-components/dropdown/empty-option';
							fieldConfig.fieldClasses = 'empty-option-dropdown';
						}
					} else {
						if (showUnassignedFilter) {
							//	Adding "(empty)" option when department is rendered as multi-select-dropdown-field
							let emptyOption = getCustomLookupUnassigned(intl);
							fieldConfig.getChoices.unshift(emptyOption);
						}
					}
				}

				if(field.name === 'status') {
					if(PCRModules.includes(options.module) || EMPLOYEE_JOURNEY_MODULES.includes(options.module)) { //TODO: FS-129510 : Bring parity for Problem fields with ticket filter fields post ember problem complete migration. Currently maintaining parity with Problem legacy
						fieldConfig.getChoices = A([ ...field.choices]);
					} else {
						fieldConfig.getChoices = A([...translatePaths(DEFAULT_STATUS_CHOICES, intl), ...field.choices]);
					}
				}

				if(options.module === 'change' && field.name === 'change_type') {
					fieldConfig.getChoices = fieldConfig.getChoices.filter(choice => choice.visible);
				}

				if(field.name === 'source') {
					fieldConfig.getChoices = fieldConfig.getChoices.filter(choice => choice.visible);
				}

				if(fieldType === 'multi-select-dropdown-field' && !field.retainPropType &&
					fieldConfig.getChoices.length > 0 && fieldConfig.getChoices.length < 5 &&
					(!field.lookupConfig?.data_source || (LOOKUP_DATA_SOURCE_MAP[field.lookupConfig.data_source] !== 'locations'))) {
					fieldConfig.inputType = 'checkbox-group';
				}

				if(field.fieldType === 'custom_checkbox') {
					fieldConfig.getChoices = [...translatePaths(LIST_VIEW_CHECK_BOX_OPTIONS, intl)];
				}

				if(field.name === 'created_at') {
					fieldConfig = dateFieldConfig(fieldConfig, currentUser, intl);
				}

				if (field.fieldType === 'custom_date') {
					fieldConfig = dateFieldConfig(fieldConfig, currentUser, intl);
					fieldConfig.fields[0].fieldOptions.maxDate = getMaxDate(5);	//	Allow future date for time period
					fieldConfig.placeholder = intl.t('fs.form.dropdown.select');

					// TODO: FS-129510 : Bring parity for Problem fields with ticket filter fields post ember problem complete migration. Currently maintaining parity with Problem legacy
					if(PCRModules.includes(options.module)) {
						fieldConfig.getChoices = A([...translatePaths(PCR_DATE_FIELD_CHOICES, intl)]);
					} else {
						fieldConfig.getChoices = A([...translatePaths(CUSTOM_DATE_FIELDS, intl)]);
					}

					if (field.restrictCustomDateRange || PCRModules.includes(options.module)) {
						fieldConfig.getChoices.pushObjects([
							{ id: `${field.name}_time_period`, label: intl.t('fs.common.date.time_period'), dependentIds: { field: [`${field.name}_date_range`] } }
						]);
					} else {
						fieldConfig.getChoices.pushObjects([
							{ id: `${field.name}_${CUSTOM_DATE_OPERATORS.last}`, label: intl.t('fs.common.date.in_the_last'), dependentIds: { field: [`${field.name}_last_date_range`] } },
							{ id: `${field.name}_${CUSTOM_DATE_OPERATORS.next}`, label: intl.t('fs.common.date.in_the_next'), dependentIds: { field: [`${field.name}_next_date_range`] } },
							{ id: `${field.name}_time_period`, label: intl.t('fs.common.date.time_period'), dependentIds: { field: [`${field.name}_date_range`] } }]
						);
					}
				}

				if((field.name === 'planned_start_date' || field.name === 'planned_end_date')
					&& (currentAccount.hasFeature('workload_management') || ['change', 'release'].includes(options.module)) // `change` module check is added as for lower plans (with change module add-on), there is a need to show the planned start and end date selectors
				) {
					fieldConfig = dateFieldConfig(fieldConfig, currentUser, intl);
					fieldConfig.fields[0].fieldOptions.maxDate = getMaxDate(5);	//	Allow future date for time period
					fieldConfig.label = field.name === 'planned_start_date' ? intl.t('fs.common.planned_start_date') : intl.t('fs.common.planned_end_date');

					// TODO: [FS-129511](https://freshworks.freshrelease.com/FS/issues/FS-129511) : Bring parity for Problem fields with ticket filter fields post ember problem complete migration. Currently maintaining parity with Problem legacy
					if(PCRModules.includes(options.module)) {
						fieldConfig.getChoices = A([...translatePaths(PCR_DATE_FIELD_CHOICES, intl)]);
					} else {
						fieldConfig.getChoices = A([...translatePaths(PLANNED_DATE_FIELDS.choices, intl)]);
					}

					fieldConfig.getChoices.pushObject({ id: `${field.name}_time_period`, label: intl.t('fs.common.date.time_period'), dependentIds: { field: [`${field.name}_date_range`] } })
				}

				if(showUnassignedFilter && field.fieldType === 'custom_lookup') {
					//	Adding "(empty)" option for the autocomplete
					fieldConfig.fieldOptions.beforeOptionsComponent = 'ui-components/dropdown/empty-option';
					fieldConfig.fieldClasses = 'empty-option-dropdown';

          updateAutoCompleteFieldLinkWithWorkspaceId(fieldConfig, field, currentAccount);
				}

				if(showUnassignedFilter && field.fieldType == 'custom_dropdown' && !field.lookupConfig){
					// Adding {empty} option to the filter choices
					fieldConfig.getChoices = [translatePaths({...CUSTOM_DROPDOWN_UNASSIGNED}, intl), ...field.choices];
				}

				if(showUnassignedFilter && field.fieldType == 'custom_dropdown' && field.lookupConfig?.data_source && LOOKUP_DATA_SOURCE_MAP[field.lookupConfig.data_source] === 'locations'){
					// Adding {empty} option to the filter choices
					let emptyOption = getCustomDropdownLocationUnassigned(intl);
					fieldConfig.getChoices.unshift(emptyOption);
				}

				if (field.name === 'default_location') {
					let emptyOption = getCustomDropdownLocationUnassigned(intl);
					fieldConfig.getChoices.unshift(emptyOption);
				}

				if (field.fieldType === 'custom_number_filter_field')
					fieldConfig = getCustomNumberFilterFieldConfig(options, field, intl, fieldMap, currentAccount, locationsService);

				if (FILTER_FIELDS_TO_SHOW_WORKSPACE_NAME.includes(field.fieldType)) {
					fieldConfig.fieldOptions = {
						...fieldConfig.fieldOptions,
						multiple: true,
						optionsComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION,
						selectedItemComponent: WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION
					}
				}

				if(field.name === 'workspace_id') {
					const isWorkspaceMultiSelectField = isWorkspaceMultiSelect(currentAccount, options.module);
					fieldConfig.optionLabelPath = 'name';
					fieldConfig.optionValuePath = 'id';
					fieldConfig.fieldOptions = {
						allowClear: false,
						optionsComponent: 'ui-components/dropdown/workspace/select-option',
						selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
					}
					if(isWorkspaceMultiSelectField) {
						fieldConfig = getMultiSelectWorkspaceFormSchema(fieldConfig, currentAccount, intl);
					}
				}

				// Adding NoneOption Choice for multi dropdowns and date fields
				if(options.filterNoneOption && options.filterNoneOption.fieldTypes.includes(field.fieldType)) {
					// Using -2 for date field, since we are using -1 for Any and it is ignored in module-view/viewHashGenerator()
					const noneOptionValue = field.fieldType === 'custom_date' ? '0' : '-1';
					fieldConfig.getChoices.unshift({
						id: noneOptionValue,
						value: noneOptionValue,
						[fieldConfig.optionLabelPath]: options.filterNoneOption.label,
						[fieldConfig.optionValuePath]: noneOptionValue
					});
				}

				fieldConfig.required = false;
				options.module === 'asset' && (fieldConfig.name = field.name);
				formSchema.pushObject(fieldConfig);
			}
		});

		/* api order is not expected ordering in interface, so modifying order before rendering,
			 this is done once per page reload, as the formschema is stored in a service
		*/

		// support all the applied filters at the top of the list view
		if(showNewFilters || PCRModules.includes(options.module)){
			fieldOrder = [...new Set(['workspace_id', // workspace should always be the first field
				...FIELD_ORDER.filter(field => selectedFields.includes(field)), // fields in fieldOrder which are selected
				...selectedFields,
				...FIELD_ORDER])];
		}

		if(fields) {
			fieldOrder.forEach((key) => {
				let field = formSchema.findBy('name', key);
				if(field) {
					orderedFormSchema.push(field);
					formSchema.removeObject(field);
				}
			});

			orderedFormSchema = [...orderedFormSchema, ...formSchema];

			return orderedFormSchema;
		}

		return [];
	},
	tasks: (options, fields, intl, fieldMap, currentAccount, currentUser, agentsGroups, locationsService) => {
		let formSchema = A([]);
		let parentFormSchema = [];
		let projectProperties = ['task_properties', 'owner_id', 'created_at', 'due_date']
		let parentProperties = TASK_PARENT_PROPERTIES;
		let isTPCRTaskType = options.isTPCRTaskType;
		let isProjectTask = options.isProjectTask;
		let taskType = options.type;

		fields.forEach(field => {

			if(isProjectTask && !projectProperties.includes(field.name)) return;
			let fieldConfig;

			if(field.fieldType in DEFAULT_FIELDS_MAP) {
				let fieldType = DEFAULT_FIELDS_MAP[field.fieldType];

				// get field config
				fieldConfig = fieldMap[fieldType](field, intl, {
					disableCamelize: true,
					...options
				}, currentAccount, null, locationsService);

				if(field.name === 'task_properties') {
					field.fieldClasses = 'task-type';
				}

				if(field.name === 'owner_id' || (isTPCRTaskType && field.name === 'parent_owner_id')) {
					let workspaceId = agentsGroups[field.fieldName === 'owner_id' ? 'selectedWorkspaceId' : 'selectedParentWorkspaceId'];
					let agentChoices = workspaceId ? agentsGroups.getMappedAllAgentsByWorkspace(workspaceId, true, false, false, null, false, options.shouldIncludeAgentsByPrivilegedWorkspaces) : agentsGroups.getMappedAllAgents();

					// append me, deactivated at runtime using custom options list component
					agentChoices.forEach((choice) => {
						if(choice.id == currentUser.userId) {
							choice.value = `${choice.value} (${intl.t('fs.common.me')})`;
						}
						if(choice.deleted) {
							choice.value = `${choice.value} (${intl.t('fs.common.deactivated')})`;
						}
					});

					fieldConfig = {
						...fieldConfig,
						label: intl.moduleName('agent', { capital: true, plural: true }),
						getChoices: A([...translatePaths(DEFAULT_AGENT_CHOICES, intl), ...agentChoices])
					}
				}

				if(field.name === 'group' || (isTPCRTaskType && field.name === 'parent_group_id')) {
					let workspaceId = agentsGroups[field.fieldName === 'group_id' ? 'selectedWorkspaceId' : 'selectedParentWorkspaceId'];
					let groupChoices = (workspaceId && workspaceId != GLOBAL_WORKSPACE_DISPLAY_ID) ? agentsGroups.getMappedAllGroupsByWorkspace(workspaceId) : agentsGroups.getMappedAllGroups();

					fieldConfig = {
						...fieldConfig,
						label: currentAccount.msp ? intl.t('fs.common.agent_groups') : intl.t('fs.common.groups'),
						getChoices: A([...translatePaths(DEFAULT_GROUP_CHOICES, intl), ...groupChoices])
					}
				}

				if((field.name === 'planned_start_date' || field.name === 'planned_end_date') && currentAccount.hasFeature('workload_management')) {
					fieldConfig = {
						...dateFieldConfig(fieldConfig, currentUser, intl),
						label :intl.t(`fs.common.${field.name}`),
						getChoices : A([
							...translatePaths(PLANNED_DATE_FIELDS.choices, intl),
							{ id: `${field.name}_time_period`, label: intl.t('fs.common.date.time_period'), dependentIds: { field: [`${field.name}_date_range`] } }
						])
					};
					fieldConfig.fields[0].fieldOptions.maxDate = getMaxDate(5);	//	Allow future date for time period
				}


				if(field.name === 'status') {
					fieldConfig = {
						...fieldConfig,
						getChoices: A([...translatePaths([{...DEFAULT_STATUS_CHOICES[0], choice_options: { deleted: "false"}}], intl), ...field.choices]),
						fieldOptions: {
							optionsComponent: 'ui-components/dropdown/options-component/choice-options-info',
							selectedItemComponent: "ui-components/dropdown/options-component/choice-deletion-info",
						},
						searchEnabled: field.choices.length > 10
					}
				}

				if(field.name === 'created_at' || field.name === 'due_date') {
					fieldConfig = dateFieldConfig(fieldConfig, currentUser, intl);
				}

				if(field.name === 'workspace_id' || (isTPCRTaskType && field.name === 'parent_workspace_id')) {
					if(!options.isMultiWorkspaceMode) return;
					const isWorkspaceMultiSelectField = isWorkspaceMultiSelect(currentAccount, options.module);
					fieldConfig = {
						...fieldConfig,
						optionLabelPath: 'name',
						optionValuePath: 'id',
						fieldOptions: {
							allowClear: false,
							optionsComponent: 'ui-components/dropdown/workspace/select-option',
							selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
						}
					};
					if(isWorkspaceMultiSelectField) {
						fieldConfig = getMultiSelectWorkspaceFormSchema(fieldConfig, currentAccount, intl);
					}
				}

				if(isTPCRTaskType && field.name === 'taskable_id') {
					fieldConfig.placeholder = intl.t('fs.workload.assignment.search.placeholder', { entityName: intl.t(`fs.modules.${taskType}`) });
					fieldConfig.link = `/search/${pluralize(taskType)}?format=json`;
					fieldConfig.fieldOptions = {
						...fieldConfig.fieldOptions,
						optionsComponent: 'module-tasks/list/search-autocomplete',
						optionQueryPath: 'term',
						getModifiedOptions: (choices) => {
							return choices.map(choice => ({
								id: choice.id,
								value: taskType === 'ticket' ? choice.ticket_display_id : choice.itil_module_display_id,
								subject: choice.subject
							}))
						}
					}
				}

				if(field.name === 'parent_status_id') {
					fieldConfig.optionLabelPath = 'name';
				}

				fieldConfig.required = false;

				//for non tpcr, need not to show parent related properties
				if(parentProperties.includes(field.name) && !isTPCRTaskType)  return;

				//separating task parent properties and pushing it at the last
				isTPCRTaskType && parentProperties.includes(field.name) ? parentFormSchema.push(fieldConfig) : formSchema.pushObject(fieldConfig);

			} else if(isTPCRTaskType && !field.default) {
				let taskCustomFieldMap = TASK_CUSTOM_FIELDS_MAP[field.type]
				let fieldType = taskCustomFieldMap.fieldType;
				let type = taskCustomFieldMap.type;

				fieldConfig = fieldMap[fieldType](field, intl, {
					disableCamelize: true,
					...options
				}, currentAccount, null, locationsService);

				if(type === 'checkbox_field') {
					fieldConfig = {
						...fieldConfig,
						getChoices : [...translatePaths(LIST_VIEW_CHECK_BOX_OPTIONS, intl)],
						optionLabelPath : 'label',
						optionValuePath : 'value'
					}
				}

				if (type === 'date_field') {
					fieldConfig = dateFieldConfig(fieldConfig, currentUser, intl);
					fieldConfig.fields[0].fieldOptions.maxDate = getMaxDate(5);	//	Allow future date for time period
					fieldConfig.placeholder = intl.t('fs.form.dropdown.select');
					fieldConfig.getChoices = A([
						...translatePaths(CUSTOM_DATE_FIELDS, intl),
						{ id: `${field.name}_${CUSTOM_DATE_OPERATORS.last}`, label: intl.t('fs.common.date.in_the_last'), dependentIds: { field: [`${field.name}_last_date_range`] } },
						{ id: `${field.name}_${CUSTOM_DATE_OPERATORS.next}`, label: intl.t('fs.common.date.in_the_next'), dependentIds: { field: [`${field.name}_next_date_range`] } },
						{ id: `${field.name}_time_period`, label: intl.t('fs.common.date.time_period'), dependentIds: { field: [`${field.name}_date_range`] } }
					]);
				}

				fieldConfig.required = false;
				formSchema.pushObject(fieldConfig);
			}
		});

		formSchema.push(...parentFormSchema);

		return formSchema;
	},
	assetListFilter: function(options, fields, intl, fieldMap, currentAccount, currentUser, agentsGroups, locationsService) {
		// streamline field choices
		const formSchema = A(FORM_CALLBACKS.commonList(options, fields, intl, fieldMap, currentAccount, currentUser, agentsGroups, locationsService));
		const orderedFormSchema = A([]);
		let field;

		formSchema.length && fields && options.fieldOrder?.forEach(key => {
			field = formSchema.findBy('name', key);
			if (field) {
				if (key === 'asset_type') {
					field.fieldOptions.allowClear = false;
				} else if (['agent', 'group'].includes(key)) {
					field.getChoices.splice(1, 2); // remove me and unassigned opts
					field.getChoices = convertChoiceIdToString({choices: field.getChoices});
				}
				field.label = options.labelMap?.[field.name] || field.label;
				orderedFormSchema.pushObject(field);
				formSchema.removeObject(field);
			}
		});

		// sort the fields
		return [...orderedFormSchema, ...formSchema];
	},
	alertListFilter: function(options, fields, intl, fieldMap, currentAccount, currentUser, agentsGroups, locationsService) {
		const formSchema = A([]);
		fields.forEach(field => {
			// get field config
			if (field.name === 'workspace_id') {
				let privilegedWs = [];
				if (currentAccount.isMultiWorkspaceMode) {
					privilegedWs = currentUser.getPrivilegedWorkspaces('view_alerts');
				}
				const allWs = {
					id: 1,
					name: intl.t('fs.workspaces.all_workspaces'),
					value: intl.t('fs.workspaces.all_workspaces'),
					paramValue: privilegedWs.map(workspace => +workspace.id),
					workspaceLogo: '/a/assets/images/workspace/all-workspaces.svg'
				};
				const privilegedWsOptions = privilegedWs.map(({ id, name, workspaceLogo, preferences }) => (
					{ id, value: name, name, workspaceLogo, paramValue: [+id],
						preferences: { logo_icon: preferences.logo_icon, logo_id: preferences.logo_id }
					}
				));
				field.choices = [allWs, ...privilegedWsOptions];
			} else if (field.name === 'acknowledged_by') {
				const workspaces = currentAccount.isMultiWorkspaceMode ? currentUser.getPrivilegedWorkspaces('view_alerts') : PRIMARY_WORKSPACE_DISPLAY_ID;
				const activeAgents = agentsGroups.getMappedAllAgentsByWorkspace(workspaces, true);
				const unAcknowledgedOptions = translatePaths(field.choices, intl);
				if(unAcknowledgedOptions[0].value.indexOf('--') === -1) {
					unAcknowledgedOptions[0].value = `-- (${unAcknowledgedOptions[0].value})`;
				}
				field.choices = [...unAcknowledgedOptions, ...activeAgents];
			}
			let fieldConfig = fieldMap[field.inputType]?.(field, intl, {
				disableCamelize: true,
				...options,
				...field.labelOptions,
				...field.fieldOptions
			}, currentAccount, null, locationsService);
			const dateRangeFields = ['occurrence_time', 'updated_at'];
			if(dateRangeFields.includes(field.name)) {
				fieldConfig = dateFieldConfig(fieldConfig, currentUser, intl);
			}

			/**
			 *  Reason for below change: We have inputType in field as `dependent-date-range-field`.
			 * Based on this input field, we will get new input field after transformation(through dateFieldConfig fn)  as `power-select-dependent-field` in fieldConfig.
			 * As we want fieldConfig inputType for DOM to be rendered properly. We are setting inputType again.
			 */

			formSchema.pushObject({
				...fieldConfig,
				...field,
				inputType: fieldConfig.inputType,
			});
		});
		return formSchema;
	},
	pirListFilter: function (
		options,
		fields,
		intl,
		fieldMap,
		currentAccount,
		currentUser,
		agentsGroups,
		locationsService
	) {
		const dateRangeFields = ['created_at'];
		const meText = ` (${intl.t('fs.common.me')})`;
		const deactivatedText = ` (${intl.t('fs.common.deactivated')})`;

		return fields.map((field) => {
			if (field.name === 'updated_by') {
				const workspaces = currentAccount.isMultiWorkspaceMode
					? currentUser.getPrivilegedWorkspaces('manage_tickets')
					: PRIMARY_WORKSPACE_DISPLAY_ID;
				const activeAgents = agentsGroups.getMappedAllAgentsByWorkspace(
					workspaces,
					true
				);
				if (activeAgents.length) {
					const existingChoiceIds = new Set(
						field.choices.map((choice) => choice.id)
					);
					const uniqueActiveAgents = activeAgents.filter(
						(agent) => !existingChoiceIds.has(agent.id)
					);

					if (uniqueActiveAgents.length) {
						field.choices = [
							...translatePaths(field.choices, intl),
							...uniqueActiveAgents,
						];
					} else {
						field.choices = translatePaths(field.choices, intl);
					}

					field.choices.forEach((choice) => {
						if (
							parseInt(choice.id) === +currentUser.userId &&
							!choice.value.includes(meText)
						) {
							choice.value += meText;
						}

						if (choice.deleted && !choice.value.includes(deactivatedText)) {
							choice.value += deactivatedText;
						}
					});
				}
			}

			// Get field config
			let fieldConfig = fieldMap[field.inputType]?.(
				field,
				intl,
				{
					disableCamelize: true,
					...options,
					...field.labelOptions,
					...field.fieldOptions,
				},
				currentAccount,
				null,
				locationsService
			);

			if (dateRangeFields.includes(field.name)) {
				fieldConfig = dateFieldConfig(fieldConfig, currentUser, intl);
			}

			return {
				...fieldConfig,
				...field,
				inputType: fieldConfig.inputType,
			};
		});
	},

	journeysFilter: (options, fields, intl, fieldMap, currentAccount, currentUser, agentsGroups, locationsService) => {

		// A lookup fieldType map for journey filter fields
		const JOURNEY_FILTER_FIELDS_MAP = {
			default_multiselect_dropdown: 'multi-select-dropdown-field',
			default_agent: 'multi-select-dropdown-field',
			default_dependent_date_range: 'dependent-date-range-field',
			default_requester: 'auto-complete',
			type_multiselect_dropdown: 'multi-select-dropdown-field'
		}

		const defaultConfig = {
			disableCamelize: true,
			...options
		}
		const getFieldConfig = (field, config = defaultConfig) => fieldMap[JOURNEY_FILTER_FIELDS_MAP[field.fieldType]]?.(field, intl, { ...config, ...field.labelOptions }, currentAccount, null, locationsService);

		const moduleDateChoicesMapping = {
			'journey-request': DATE_CHOICES.slice(0, -1),
			'journey-request-activity': PLANNED_DATE_FIELDS.choices
		};

		const date_choices = moduleDateChoicesMapping[options.module];
		// 'Select a time period' option is removed in DATE_CHOICES. This will be added field specifically below.

		return fields.map((field) => {
			let fieldConfig;

			switch(field.fieldType) {
				case 'default_dependent_date_range':
					field.choices = translatePaths([...date_choices,
						{ id: `${field.name}_time_period`, label: 'fs.common.date.time_period', dependentIds: { field: [`${field.name}_date_range`] } }
					], intl);
					fieldConfig = dateFieldConfig(getFieldConfig(field), currentUser, intl);
					break;

				case 'default_agent':
					fieldConfig = allAgentsFieldConfig(getFieldConfig(field), agentsGroups, intl, currentUser);
					break;

				case 'default_requester':
					fieldConfig = getFieldConfig(field);
					fieldConfig.placeholder = intl.t('fs.common.requester_name_or_email');
					fieldConfig.link = '/search/autocomplete/requesters?all_users=true';	// to include deactivated users
					// TODO: include_guest_users param for requestedFor
					fieldConfig.fieldOptions.optionsComponent = REQUESTER_AUTOCOMPLETE_FIELD_MAP;
					break;

				case 'type_multiselect_dropdown': {
					const typeConfig = { ...defaultConfig,
						fieldOptions: {
							hasGroupOptions: true
						},
						getChoices: field.choices.map((choice) => {
							return {
								groupName: choice['category_name'],
								options: choice['journey_types']
							}
						})
					};
					fieldConfig = getFieldConfig(field, typeConfig);
					break;
				}

				default:
					fieldConfig = getFieldConfig(field);
			}

			return fieldConfig;
		});
	}
}

export { FORM_CALLBACKS, dateFieldConfig, calculatePosition, calendarToggle };
