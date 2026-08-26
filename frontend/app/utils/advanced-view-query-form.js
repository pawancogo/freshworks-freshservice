import BrowserUtils from 'freshservice/utils/browser-utils';

import { checkIfDOMVisibleOnScreen } from 'freshservice/utils/dom-utils';
import { getMinDate, getMaxDate, helpdeskDateFormats } from 'freshservice/constants/date-time';
import { A } from '@ember/array';
import { typeOf } from '@ember/utils';
import { set } from '@ember/object';
import { isArray } from '@ember/array';

import { WORKSPACE_PRIMARY_FILTER, WORKSPACE_GLOBAL_FILTER } from 'freshservice/constants/common/form-field-configs/default';
import { LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { getCustomDropdownUnassigned } from 'freshservice/constants/filter-fields-options';
import { AUTOCOMPLETE_FIELDS, DEPARTMENT_FIELD_NAMES } from 'freshservice/constants/module-view';
import { MULTIPLE_DD_OPERATORS, ENHANCED_NESTED_FIELDS, IMPACTED_SERVICES_AUTOCOMPLETE_FIELDS, VALID_WITH_NESTED_FIELDS } from 'freshservice/constants/advanced-view-query-form';
import { MODULES_WITH_WS_AUTOCOMPLETE } from 'freshservice/constants/module-view';
import { isLocationsLookupField, modifyIncomingValueForChangeLocationsLookupField } from 'freshservice/utils/locations-lookup-utils';

import { deepCloneNestedObject } from 'freshservice/utils/common';

const calculatePosition = (trigger) => {
	let pageSidebar = document.querySelector('.page-sidebar');
	let dropdown = document.getElementById(trigger.getAttribute('aria-owns'));
	let isSafari = BrowserUtils.isCurrentBrowser('Safari');
	let wrapper = '#basic-advanced-filter-combo';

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

const calendarToggle = (isOpen = false) => {
	let bannerHeight = 0;
	let isSafari = BrowserUtils.isCurrentBrowser('Safari');//Follow up PR: Safari for adv filter : need to change the .fieldset-wrapper to something in advanced view query form component
	// safari issue https://bugs.webkit.org/show_bug.cgi?id=160953 and suggested hack wont work
	let wrapperClass = '#basic-advanced-filter-combo';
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

const getDateFieldOptions = (allowFutureDates, currentAccount, currentUser, intl) => {
	return {
		allowClear: false,
		translations: {
			cancel: intl.t('fs.common.cancel'),
			update: intl.t('fs.common.update'),
			clear: intl.t('fs.common.clear'),
			month: intl.t('fs.common.month'),
			year: intl.t('fs.common.year'),
		},
		minDate: getMinDate(2011),
		maxDate: allowFutureDates ? getMaxDate(5) : getMaxDate(),
		calculatePosition,
		calendarToggle,
		dateFormat: helpdeskDateFormats[currentAccount.dateFormat],
		positionClass: 'repositionfor-sidebar',
		defaultValue: {
			from: currentUser.moment.moment().subtract(1, 'months').startOf('day').locale('en').toISOString(),
			to: currentUser.moment.moment().startOf('day').locale('en').toISOString()
		}
	};
}

const isAutoCompleteField= (fieldName, currentAccount) => {
	if ((!AUTOCOMPLETE_FIELDS.includes(fieldName)) // check if field supports autocomplete
			 || (DEPARTMENT_FIELD_NAMES.includes(fieldName) && !currentAccount.hasFeature('department_search')) // feature check handling for department field
			 || (fieldName === 'created_by' && !currentAccount.hasTempFeature('created_by_field'))) // feature check handling for created_by_field
	{
		return false;
	}
	return true;
}

const processQueryHashForAdvancedViewQueryForm = (filterConditions, selectedView, currentAccount, module) => {
	let dropdownAttributes = ['responder_id', 'status', 'owner_id', 'agent_id'];
	let formModel = {};
	if(filterConditions) {
		filterConditions.forEach((field) => {
			if(field.condition === 'tags') {
				formModel[field.condition] = field.value.map(value => (typeOf(value) === 'object' ? value : { value }));
			} else if(isAutoCompleteField(field.condition, currentAccount) && !isApiSourcedAutocompleteField(field.condition)) {
				let meta = A(selectedView?.meta?.[field.condition]);
				formModel[field.condition] = field.value.map(v => {
					// data is taken from meta after creating view
					if(typeOf(v) === 'string') {
						let obj = meta.findBy('id', +v);
						return {
							id: obj.id.toString(),
							value: obj.name,
							name: obj.name || obj.value
						};
					}
					// data directly comes from form-serv
					else {
						const result = {
							id: v.id,
							name: v.value || v.name,
							value: v.value || v.name
						}
						if(v.workspace) {
							result.workspace = {
								id: v.workspace.id,
								name: v.workspace.name
							}
						}
						return result;
					}
				});
			} else if(dropdownAttributes.includes(field.condition)) {
				formModel[field.condition] = field.value.map(v => +v);
			} else if(module === 'change' && isLocationsLookupField(field)) {
				formModel[field.condition] = modifyIncomingValueForChangeLocationsLookupField(field.value);
			} else {
				formModel[field.condition] = field.value;
			}

			if(MULTIPLE_DD_OPERATORS.includes(field.operator) && !isArray(field.value)) {
				formModel[field.condition] = [field.value];
			}

			field.nested_fields?.forEach(nestedField => {
				formModel[nestedField.condition] = nestedField.value;
			});

		});
	}
	return formModel;
}

// custom lookup 'location' field config
const setLocationConfig = (field, config, locationsService) => {
	if (field.lookupConfig?.data_source &&
		LOOKUP_DATA_SOURCE_MAP[field.lookupConfig.data_source] === 'locations') {
		config.optionLabelPath = 'name';
		config.optionValuePath = 'id';
		if (!config.fieldOptions) config['fieldOptions'] = { allowClear: true };
		set(config.fieldOptions, 'optionsComponent', 'ui-components/dropdown/location');
		config.getChoices = locationsService.choices;
	}
}

const getDefaultAdvancedQueryHash = (currentAccount, module) => {
	if (currentAccount.isMultiWorkspaceMode) {
		const workspaceFilter = deepCloneNestedObject(WORKSPACE_GLOBAL_FILTER);
		updateMultiWorkspaceFilterOperator(workspaceFilter, currentAccount, module);
		return { 'all': [workspaceFilter] };
	}
	// send primary workspace details, as we don't get these from API
	else if(currentAccount.isSingleWsMode){
		const workspaceFilter = deepCloneNestedObject(WORKSPACE_PRIMARY_FILTER);
		updateMultiWorkspaceFilterOperator(workspaceFilter, currentAccount, module);
		return { 'all': [workspaceFilter] };
	}
	return null;
}

const transformQueryHashToAdvancedQueryHash = (selectedView, currentAccount, module) => {
	if(selectedView?.queryHash) {
		let updatedQueryHash = selectedView.queryHash?.map(query => {
			if (query.operator === 'is_greater_than') {
				if (query.value.from && query.value.to) {
					return {...query, operator: 'is_in_the_range'};
				} else if (query.value === 'two_months' || query.value === 'six_months') {
					return {...query, operator: 'in_the_last'};
				} else if(query.value == '-1') {
					return null;
				} else {
					return {...query, operator: 'on'};
				}
			} else if (query.operator === 'due_by_op') {
				//skip entries for fr-due-by and due-by => these fields will be treated as date fields in adv filters
				return null;
			}
			return query;
		}).filter(query => query !== null); // Remove null entries;

		return {'all': updatedQueryHash};
	}
	return getDefaultAdvancedQueryHash(currentAccount, module);
}

const defaultBasicQueryHash = (advancedQueryHash, currentAccount, isWorkspaceMultiSelectField) => {
	let queryHash = [
		{ condition: 'created_at', operator: 'is_greater_than', type: 'default', value: 'six_months'}
	];

	const workspaceFilter = advancedQueryHash?.all?.find(obj => obj.condition === 'workspace_id');

	if(workspaceFilter) {
		queryHash.push(workspaceFilter);
	} else if (currentAccount.isMultiWorkspaceMode) {
		const workspaceFilter = deepCloneNestedObject(WORKSPACE_GLOBAL_FILTER);
		updateMultiWorkspaceFilterOperator(workspaceFilter, isWorkspaceMultiSelectField);
		queryHash.push(workspaceFilter);
	}
	else if(currentAccount.isSingleWsMode){
		const workspaceFilter = deepCloneNestedObject(WORKSPACE_PRIMARY_FILTER);
		updateMultiWorkspaceFilterOperator(workspaceFilter, isWorkspaceMultiSelectField);
		queryHash.push(workspaceFilter);
	}
	return queryHash;
}

const processNestedFieldChoicesForAdvForm = (fieldChoices, showUnassignedFilter, intl) => {
	let choices = deepCloneNestedObject(fieldChoices);
	const emptyOption = getCustomDropdownUnassigned(intl);

	const addEmptyOption = (choice) => {
		if (showUnassignedFilter && choice.nested_options && choice.nested_options.length > 0) {
			choice.nested_options = [emptyOption, ...choice.nested_options];
		}

		if (choice.nested_options && choice.nested_options.length > 0) {
			choice.nested_options.forEach((nestedChoice) => {
				addEmptyOption(nestedChoice);
			});
		}
	};

	choices.forEach((choice) => {
		addEmptyOption(choice);
	});

	if (showUnassignedFilter) {
		choices = [emptyOption, ...choices];
	}

	return choices;
};

// autocomplete fields whose values are fetched from API
const isApiSourcedAutocompleteField = (fieldName) => {
	return IMPACTED_SERVICES_AUTOCOMPLETE_FIELDS.includes(fieldName);
};

const isEnhancedNestedField = (fieldName) => { // Nested field will have key choices for first level (eg. Associated inventory categoty -> 'Inventory category' 'is' 'Assets' -> choices: 'Asset name', 'Type' (the nested field will have dropdown choices for first level condition)
	return ENHANCED_NESTED_FIELDS.includes(fieldName);
};

const isValidWithNestedValues = (fieldName) => { // Parent and nested field together are considered as a single field.
	return VALID_WITH_NESTED_FIELDS.includes(fieldName);
};

const updateMultiWorkspaceFilterOperator = (filter, isWorkspaceMultiSelectField) => {
	if(isWorkspaceMultiSelectField) {
		filter.operator = 'is_in';
	}
}

export {
	getDateFieldOptions,
	processQueryHashForAdvancedViewQueryForm,
	setLocationConfig,
	getDefaultAdvancedQueryHash,
	transformQueryHashToAdvancedQueryHash,
	processNestedFieldChoicesForAdvForm,
	isApiSourcedAutocompleteField,
	isEnhancedNestedField,
	isValidWithNestedValues,
	defaultBasicQueryHash
}
