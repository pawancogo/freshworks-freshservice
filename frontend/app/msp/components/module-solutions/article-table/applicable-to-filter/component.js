import Component from "@glimmer/component";
import { getOwner } from '@ember/application';
import { inject as service } from '@ember/service';
import EmberObject, { action, set } from "@ember/object";
import { tracked } from "@glimmer/tracking";

import { deepCloneNestedObject } from 'freshservice/utils/common';
import translatePaths from 'freshservice/utils/translate-path-value';
import { APPLICABILITY_QUERY_PARAMS, APPLICABILITY_FILTER_ENUM, APPLICABILITY_FILTER_OPTIONS } from 'freshservice/msp/constants/solutions/article';


export default class ApplicableToFilter extends Component {
	applicabilityFilterOptions;
	applicabilityFilterEnum = APPLICABILITY_FILTER_ENUM;
	@tracked showAutoCompleteInput = false;
	@tracked isDropdownOpen = false;
	@tracked tempSelectedFilter;
	@tracked clients = [];
	@tracked dropdownRef;

	@service router;
	@service intl;
	@service store;

	constructor() {
		super(...arguments);
		this.clients = EmberObject.create(getOwner(this).ownerInjection());
		this.applicabilityFilterOptions = translatePaths(deepCloneNestedObject(APPLICABILITY_FILTER_OPTIONS), this.intl);
		this.updateSelectedFilterBasedOnUrl();
	}

	get isAllClientsFilterSelected() {
		return this.args.selectedFilter === APPLICABILITY_FILTER_ENUM.ALL;
	}

	get selectedFilterLabel() {
		return this.applicabilityFilterOptions.find(option => option.value === this.args.selectedFilter)?.label;
	}

	get autocompletePropertyName() {
		return this.tempSelectedFilter?.value === this.applicabilityFilterEnum.APPLICABLE ? 'applicableTo' : 'notApplicableTo';
	}

	clearPreviousSelection(propertyName) {
		set(this.clients, propertyName, undefined);
	}

	/**
	 * While transition from one route to another, the selected filter should be updated based on the url,
	 * This method checks if the correct filter is selected based on the url and updates the selected filter
	 * if the selected filter is not as per the url
	 */
	updateSelectedFilterBasedOnUrl() {
		const urlQueryParams = this.router.currentRoute.queryParams;
		if(this.args.selectedFilter === APPLICABILITY_FILTER_ENUM.ALL) {
			// if the selectedFilter is All clients, then check if the url has any of the filter query params
			// if yes, then update the selected filter based on the query param
			let applicableToType, applicableToClientId;
			if(urlQueryParams[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.APPLICABLE]]) {
				applicableToClientId = urlQueryParams[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.APPLICABLE]];
				applicableToType = APPLICABILITY_FILTER_ENUM.APPLICABLE;
			} else if (urlQueryParams[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE]]) {
				applicableToClientId = urlQueryParams[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE]];
				applicableToType = APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE;
			}
			const client = applicableToClientId && this.store.peekRecord('workspace', applicableToClientId);
			applicableToType && this.args.onApplicableToFilterChange?.(applicableToType, client);
		} else {
			// if the selected filter is Specific clients, and the url doesn't have the query param for the selected filter,
			// it means the selected filter is All clients
			if(!urlQueryParams[APPLICABILITY_QUERY_PARAMS[this.args.selectedFilter]]) {
				this.args.onApplicableToFilterChange?.(APPLICABILITY_FILTER_ENUM.ALL);
			}
		}
	}


	@action
	closeDropdown() {
		this.showAutoCompleteInput = false;
		if (this.dropdownRef) {
			this.dropdownRef.actions.close();
		}
	}

	@action
	onOpenDropdown() {
		this.isDropdownOpen = true;
	}

	@action
	onCloseDropdown() {
		this.isDropdownOpen = false;
		this.showAutoCompleteInput = false;
	}

	@action
	onOptionChange(object, propertyName, value) {
		const propertyValueToClear = propertyName === 'applicableTo' ? 'notApplicableTo' : 'applicableTo';
		this.clearPreviousSelection(propertyValueToClear);
		set(this.clients, propertyName, value);
		this.closeDropdown();
		this.args.onApplicableToFilterChange?.(this.tempSelectedFilter.value, value);
	}

	@action
	onApplicableToFilterChange(selectedFilter, dropdown) {
		this.tempSelectedFilter = selectedFilter;
		this.dropdownRef = dropdown;
		if(selectedFilter.value === APPLICABILITY_FILTER_ENUM.ALL) {
			this.clearPreviousSelection('applicableTo');
			this.clearPreviousSelection('notApplicableTo');
			this.closeDropdown();
			this.args.onApplicableToFilterChange?.(selectedFilter.value);
		} else {
			this.showAutoCompleteInput = true;
		}
	}
}
