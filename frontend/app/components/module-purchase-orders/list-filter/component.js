import Component from "@glimmer/component";
import { computed } from "@ember/object";
import { inject as service } from "@ember/service";
import { jsonStringify } from "freshservice/utils/common";
import { sortWorkspaces } from "freshservice/utils/workspace";
import { isEmpty } from "@ember/utils";
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import translatePaths from 'freshservice/utils/translate-path-value';
import {
	DEFAULT_FILTER,
	PO_FILTER_FIELDS,
	SEARCHABLE_FIELDS
} from 'freshservice/constants/purchase-orders/list-filter';
import { WORKSPACE_FILTER_FIELD, ALL_WORKSPACES_OPTION, WORKSPACE_DEFAULT_FILTER } from 'freshservice/constants/common/form-field-configs/default';
import { getD42VendorAutocompleteUrl } from 'freshservice/constants/d42';

export default class ListFilterComponent extends Component {
	@service store;
	@service fetch;
	@service currentAccount;
	@service currentUser;
	@service intl;

	@tracked filterFields;
	workspaceEnabled = this.currentAccount.isMultiWorkspaceMode;

	constructor() {
		super(...arguments);
		this.searchableFields = SEARCHABLE_FIELDS;
		this._initFilterOptions();
	}

	get isD42Enabled() {
		return this.currentAccount.hasTempFeature('itam_powered_from_device42');
	}

	@computed("args.filter")
	get filterParam() {
		if (this.workspaceEnabled) {
			// set all workspaces as default value
			if (!this.args.filter || this.args.filter === 'all') {
				return [ WORKSPACE_DEFAULT_FILTER ];	
			}
			const filter = JSON.parse(this.args.filter);
			if (this.args.filter.includes(WORKSPACE_DEFAULT_FILTER.condition)) {
				return filter;
			} else {
				return [...filter, WORKSPACE_DEFAULT_FILTER ];
			}
		} else {
			if (this.args.filter === 'all') return null;
			return JSON.parse(this.args.filter || null);
		}
	}

	_initFilterOptions() {
		let filterFields;
		if (this.workspaceEnabled) {
			const workspaces = this.currentUser.getPrivilegedWorkspaces('view_purchase_orders', false, false);
      sortWorkspaces(workspaces, this.currentAccount.workspaceOrderedIds);
			workspaces.unshift(ALL_WORKSPACES_OPTION);
			translatePaths(ALL_WORKSPACES_OPTION, this.intl);
			filterFields = [{...WORKSPACE_FILTER_FIELD, choices: workspaces}, ...PO_FILTER_FIELDS];
		} else {
			filterFields = Object.assign([], PO_FILTER_FIELDS);
		}
		
		// For D42-enabled accounts, modify the vendor field to use custom search
		if (this.isD42Enabled) {
			filterFields = filterFields.map(field => {
				if (field.name === 'vendor_id') {
					return {
						...field,
						// Override the search behavior for D42
						customSearch: (value) => getD42VendorAutocompleteUrl(value),
						searchTarget: 'results',
						optionValue: 'id',
						optionName: 'text',
						nullKey: 'name'

					};
				}
				return field;
			});
		}
		
		this.filterFields = filterFields
	}

	@action
	resetFilter() {
		this.args.resetFilter(jsonStringify(DEFAULT_FILTER));
	}

	@action
	applyFilter(filters) {
		filters = !isEmpty(filters) ? jsonStringify(filters) : "all";
		if (this.workspaceEnabled) {
			// remove all workspaces option
			let workspaceCondition = jsonStringify(WORKSPACE_DEFAULT_FILTER);
			// replace workspace condition with/out ',' combination
			filters = filters.replace(`${workspaceCondition},`, '').replace(`,${workspaceCondition}`, '').replace(workspaceCondition, '');
		}
		this.args.applyFilter(filters);
	}

}
