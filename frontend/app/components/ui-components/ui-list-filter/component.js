import Component from '@ember/component';
import { get, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { task, timeout } from 'ember-concurrency';
import { A, isArray } from '@ember/array';
import { isBlank, isEmpty } from '@ember/utils';
import { FILTER_OPTIONS_NONE } from 'freshservice/constants/filter-fields-options';
import translatePaths from 'freshservice/utils/translate-path-value';

const FILTER_DEBOUNCE_MS = 350;

const REQUEST_OPTIONS = { method: 'GET' };

const FILTER_OPERATORS = {
	'date'		: 'is_greater_than',
	'checkbox': 'is',
	'dropdown': 'is_in'
}

const OPTIONS_TO_REMOVE = ["any", "any_time"];

export default Component.extend({
	classNames: 'ui-list-filter fields',
	translationPath:"fs.applications.detail.",

	store: service(),
	fetch: service(),
	intl: service(),

	selectedFilter: null,
	filterFieldKeys: A([]),

	get isModernPage() {
		return window.mode === 'modern-ui';
	},

	init() {
		this._super(...arguments);

		translatePaths(FILTER_OPTIONS_NONE, this.intl);
		this._customizeDropdownOptions();
		set(this, 'selectedFilter', {});
		set(this, 'filterFieldKeys', Object.keys(this.filterFields));
	},

	didReceiveAttrs() {
		this._super(...arguments);
		this._prePopulateFromQueryParams();
	},

	searchOptions: task(function* (field, fieldOptions, value) {
		if (isBlank(value) || value.length < 2) {
			return [];
		}

		yield timeout(FILTER_DEBOUNCE_MS);

		// Standard search logic
		let searchURL = fieldOptions.customSearch ? fieldOptions.customSearch(value) : `${fieldOptions.searchLink}?q=${value}&qf=name`;

		let response = yield get(this, 'fetch').request(searchURL, REQUEST_OPTIONS);
		let results = response[fieldOptions.searchTarget];
		
		if ( !fieldOptions.hideNullInDropdown ) {
			//Adding none option to the search result
			results.push(FILTER_OPTIONS_NONE[0]);
		}


		let selecterIds = [];
		let selectedFilterOptions = get(this, "selectedFilter")[field];
		selectedFilterOptions && selectedFilterOptions.map(filter => selecterIds.push(filter.name));

		// removing selected filter values from search result
		//nullkey is set for D42 vendor field, where response is not in the same format as non-D42 vendor field.
		results = results.filter(result => !selecterIds.includes(result.id))
		.map(result => ({
			name: result[fieldOptions.optionValue],
			value: result.id === 'NULL' && fieldOptions.nullKey ? result[fieldOptions.nullKey] : result[fieldOptions.optionName]
		  }));

		return results;

	}).restartable(),

	//set additional data in field choices
	_customizeDropdownOptions() {
		let filterFields = get(this, 'filterFields');
		let mappedChoices;
		let value;
		filterFields.forEach(field => {
			mappedChoices = field.choices.map(choice => {
				value = get(choice, "value") || (choice.key && get(this, 'intl').t(choice.key)) || get(choice, "name");
				set(choice, "value", value);
				set(choice, "selectType", field.selectType);
				return choice;
			});
			set(field, "choices", mappedChoices);
		});
	},

	// Pre-populate selections in filter fields from query params, if present
	_prePopulateFromQueryParams() {
		let _fields = get(this, 'filterFields');	// all application filter fields
		let _filterParams = get(this, 'filterParam');	//filter params from localstore
		let _selectedFilter = {};

		get(this, 'filterFieldKeys').forEach(filter => {
			if ( this.filterFields[filter].comboFilterField ) {
				set(this.filterFields[filter], 'val', '');
			}
		});

		if (!isEmpty(_filterParams)) {
			let data;
			let filterField;
			let filterFieldOptions;
			let selectType;
			let selectedOptions;
			let hasFieldOptions;
			let allowCustomOptions;
			_filterParams.forEach(filterParam => {

				filterField = _fields.find(item => item.name === filterParam.condition);
				if (filterField) {
					filterFieldOptions = filterField.choices;
					selectType = filterField.selectType;
					allowCustomOptions = filterField.allowCustomOptions;
					// Transform saved filter params (server format) into dropdown option objects to render
					// If it is allowcreate populate all values from params
					selectedOptions = selectType === "multi-select" && !allowCustomOptions  ? this._getSelectedOptions(filterParam, filterField.default) : filterParam;
					hasFieldOptions = !isEmpty(filterFieldOptions) && isArray(filterFieldOptions);
					if (filterField.comboFilterField) {
						// Combo fields
						set(filterField, 'val', filterParam.value);
						data = filterFieldOptions.find((filter) => filter.name === filterParam.operator);
					} else if (hasFieldOptions && !allowCustomOptions) {
						// fields with pre fetched options
						data = this._prePopulateField(selectedOptions, filterFieldOptions, filterField.dataSelectorKey, selectType);
					} else {
						// auto complete fields
						data = filterParam.data;
					}
					_selectedFilter[filterParam.condition] = data;
				}
			});
		}

		set(this, 'selectedFilter', _selectedFilter);
	},

	_getSelectedOptions(filterParam, defaultField) {
		return defaultField ? filterParam.value.split(",") :  filterParam.data.split(",");
	},

	_prePopulateField(selectedOptions, filterFieldOptions, key, selectType) {
		if (selectType === "multi-select") {
			return selectedOptions.map(val => filterFieldOptions.find(option => (option[key] === val)));
		}
		else {
			return filterFieldOptions.find(option => (option[key] === selectedOptions.value));
		}
	},

	// Transform filter params into server format
	_prepareFilterParams() {
		let selectedFilters = get(this, `selectedFilter`);
		let filterFields =  get(this, 'filterFields');

		let removeEmptyFilterValues = (key) => !(isEmpty(selectedFilters[key]) || (selectedFilters[key].selectType === "select" && OPTIONS_TO_REMOVE.includes(selectedFilters[key].name)));

		let createFilterParam = (key) => {

			let filterField = filterFields.find(item => item.name === key);
			let selectedFilter = selectedFilters[key];
			let isSingleSelect = (filterField.selectType === "select");
			let operator = filterField.comboFilterField ? selectedFilter.name : FILTER_OPERATORS[filterField.fieldType];

			let name = filterField.comboFilterField ? filterField.val : isSingleSelect ? selectedFilter[filterField.dataSelectorKey] : this._generateFilterValue(filterField, selectedFilter);

			let param = {};
			param['condition'] 	= key;
			param['operator'] 	= operator;
			param['value'] 			= name;

			if (this.searchableFields && this.searchableFields.includes(key)) {
				// used to prepopulate auto complete filter fields value
				param['data'] = selectedFilter;
			}

			if (filterField.default === false && filterField.fieldType === "dropdown") {
				// used while prepopulating filter params for custom dropdown fields
				param['data'] = selectedFilter.map(filter => {
					return filter[filterField.dataSelectorKey];
				}).join();
			}

			return param;
			};

		return Object.keys(selectedFilters)
			.filter(removeEmptyFilterValues)
			.map(createFilterParam);
	},

	_generateFilterValue(filterField, selectedFilter) {
		return selectedFilter.map(filter => {
			// remove the unique string added to avoid dropdown option Id collision before applying filter
			if (filterField.default === false && filterField.fieldType === "dropdown") {
				let value = filter[filterField.dataSelectorKey];
				return value.substr(value.lastIndexOf('-')+1, value.length);
			}
			else {
				return filter[filterField.dataSelectorKey];
			}

		}).join();
	},

	actions: {
		hideCreateOptionOnSameName(filter, field, searchTerm) {
				// 1. If typed value is in choices , 2. If typed value is already selected
				return !field.choices.find(val => val.value === searchTerm) && !this.selectedFilter?.[filter]?.find(val => val.value === searchTerm);
		},
		createOption(filter, customOption) {
			let option = [...(this.selectedFilter[filter] || [])];
			option.push({
				value: customOption,
				name: customOption,
				selectType: 'multi-select'
			});
			set(this, `selectedFilter.${filter}`, option);
		},
		customSuggestion(searchTerm) {
			return this.intl.t('fs.common.search_placeholder', {term: searchTerm});
		},
		setFilter(filter, field, selected) {
			set(this, `selectedFilter.${filter}`, selected);
		},

		resetFilter() {
			get(this, 'filterFieldKeys').forEach(filter => {
				set(this, `selectedFilter.${filter}`, null);
				if ( this.filterFields[filter].comboFilterField ) {
					set(this.filterFields[filter], 'val', '');
				}
			});
			get(this, 'resetFilter')();
		},

		applyFilter() {
			let filters = this._prepareFilterParams();
			get(this, 'applyFilter')(filters);
		}
	}
});
