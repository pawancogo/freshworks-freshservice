import Component from '@ember/component';
import { get, set, computed } from '@ember/object';
import { inject as service } from '@ember/service';
import { jsonStringify } from 'freshservice/utils/common';
import { isEmpty } from '@ember/utils';
import translatePaths from 'freshservice/utils/translate-path-value';
import {
	isDefaultFilter,
	getDefaultFilter,
	APPLICATION_FILTER_FIELDS,
	SOURCE_FILTER,
	CUSTOM_FILTER_FIELDS_OPTIONS,
	SEARCHABLE_FIELDS
} from 'freshservice/constants/sam/list-filter';
import { WORKSPACE_FILTER_FIELD, ALL_WORKSPACES_OPTION, WORKSPACE_DEFAULT_FILTER } from 'freshservice/constants/common/form-field-configs/default';

export default Component.extend({
	store: service(),
	fetch: service(),
	currentAccount: service(),
	intl: service(),

	searchableFields: SEARCHABLE_FIELDS,
	filterParam: computed('filter', function () {
		let filter = get(this, 'filter');
		if (this.workspaceEnabled) {
			// set all workspaces as default value
			if (!filter || filter === 'all') {
				return [ WORKSPACE_DEFAULT_FILTER ];
			}
			if (isDefaultFilter(filter, this.currentAccount)) {
				filter = JSON.stringify(getDefaultFilter(this.currentAccount));
			}
			if (filter.includes(WORKSPACE_DEFAULT_FILTER.condition)) {
				return JSON.parse(filter);
			} else {
				return [...JSON.parse(filter), WORKSPACE_DEFAULT_FILTER ];
			}
		} else {
			if (filter === 'all') return null;
			return isDefaultFilter(filter, this.currentAccount) ? getDefaultFilter(this.currentAccount) : JSON.parse(filter || null);
		}
	}),

	init() {
		this._super(...arguments);
		this.set('applicationFields', this.store.peekAll('application-field'));
		this._initFilterOptions();
	},

	// Prepare filter options for rendering
	_initFilterOptions() {
		set(this, 'workspaceEnabled', get(this, 'currentAccount').isMultiWorkspaceMode);
		let applicationFields = get(this, 'applicationFields').toArray();
		let filterFields;
		let supportedCustomFilterFieldTypes = ["checkbox-field", "power-select-field", "datetime-field"];

		if (this.workspaceEnabled) {
			const workspaces = this.currentUser.getPrivilegedWorkspaces('view_ci');
			workspaces.unshift(ALL_WORKSPACES_OPTION);
			translatePaths(ALL_WORKSPACES_OPTION, this.intl);
			filterFields = [{...WORKSPACE_FILTER_FIELD, choices: workspaces}, ...APPLICATION_FILTER_FIELDS];
		} else {
			filterFields = Object.assign([], APPLICATION_FILTER_FIELDS);
		}

		const sourceList = Object.entries(this.meta.dashboardCardAttrs?.source_list)?.map(([name, value]) => ({ name, value })) || [];
		filterFields.push(SOURCE_FILTER);
		set(SOURCE_FILTER, 'choices', sourceList);

		applicationFields.forEach((field) => {
			if (field.custom && supportedCustomFilterFieldTypes.includes(field.inputType)) {
				let customFilterField = this._setCustomFieldOptions(field);
				filterFields.push(customFilterField);
			}
		});

		set(this, 'filterFields', filterFields);
	},

	_setCustomFieldOptions(field) {
		let customFieldOptions = Object.assign([], CUSTOM_FILTER_FIELDS_OPTIONS[field.domType]);
		set(customFieldOptions, 'name', field.name);
		set(customFieldOptions, 'label', field.label);
		if(field.domType == "dropdown_blank") {
			set(customFieldOptions, 'choices', field.getChoices.toArray());
		}
		return customFieldOptions;
	},

	actions: {
		resetFilter() {
			get(this, 'resetFilter')();
		},
		applyFilter(filters) {
			filters = !isEmpty(filters) ? jsonStringify(filters) : "all";
			if (this.workspaceEnabled) {
				// remove all workspaces option
				let workspaceCondition = jsonStringify(WORKSPACE_DEFAULT_FILTER);
				// replace workspace condition with/out ',' combination
				filters = filters.replace(`${workspaceCondition},`, '').replace(`,${workspaceCondition}`, '').replace(workspaceCondition, '');
			}
			get(this, 'applyFilter')(filters);
		}
	}
});
