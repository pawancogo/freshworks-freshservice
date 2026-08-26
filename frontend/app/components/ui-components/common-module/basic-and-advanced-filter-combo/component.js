/**
 * USAGE OF THE COMPONENT
 *
 * 
 **/

import Component from '@glimmer/component';

import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { getOwner } from '@ember/application';
import { pluralize } from 'ember-inflector';

import { 
	FILTER_TYPES,
	BASIC_FILTER_ID,
	ADVANCED_FILTER_ID
} from 'freshservice/constants/advanced-view-query-form';
import { hookDynamicBannerBasedCalc, isObjectEmpty } from 'freshservice/utils/common';

export default class UiComponentsCommonModuleBasicAndAdvancedFilterCombo extends Component {

	@service intl;
	@service store;

	moduleService = null;
	filterTypeButtons = FILTER_TYPES(this.intl);
	config = this.args.moduleConfig;

	@tracked selectedView = this.args.modelView;
	@tracked activeFilterType = this.getSelectedFilterType();
	@tracked showSwitchToBasicModal = false;

	get showAdvancedFilter() {
		return this.activeFilterType === ADVANCED_FILTER_ID;
	}

	constructor() {
		super(...arguments);
		this.moduleService = getOwner(this).lookup(`service:${pluralize(this.args.moduleConfig.module)}`);
	}

	@action
	onFilterTypeButtonsInsert() {
		const filterTypeButtonsEl = document.querySelector('#basic-advanced-filter-toggler');
		let dependentElements = []; let additionalTopSpacing = 0;

		if(this.args.sidebarFilterTopCalcInfo) {
			const sidebarFilterTopCalcInfo = this.args.sidebarFilterTopCalcInfo;
			dependentElements = sidebarFilterTopCalcInfo.dependentElements;
			additionalTopSpacing = sidebarFilterTopCalcInfo.additionalTopSpacing;
		}

		hookDynamicBannerBasedCalc([
			{ el: filterTypeButtonsEl, dependencies: dependentElements, additionalTopSpacing }
		]);
	}

	@action
	onViewChange(viewId) {
		this.selectedView = this.store.peekRecord(this.config.moduleViewModel, viewId);
		this.activeFilterType = this.getSelectedFilterType();//This method gets called on apply filters as well, so use this to update the type
	}
	
	@action
	onFilterTypeChange(selectedFilter) {
		if(selectedFilter.id === BASIC_FILTER_ID && (this.moduleService.viewAdvancedQueryHash || this.selectedView?.advancedQueryHash)) {//If the filter has advanced query hash(saved or unsaved)
			this.toggleSwitchToBasicModal(true);
			return;
		}
		this.activeFilterType = selectedFilter.id;
	}

	@action
	toggleSwitchToBasicModal(bool) {
		this.showSwitchToBasicModal = bool;
	}

	@action
	switchToBasic() {
		this.activeFilterType = BASIC_FILTER_ID;
		this.toggleSwitchToBasicModal(false);
	}

	getSelectedFilterType(){
		if(this.args.ignoreLocalStorageData) {
			return (this.selectedView?.advancedQueryHash && !isObjectEmpty(this.selectedView?.advancedQueryHash)) ? ADVANCED_FILTER_ID : BASIC_FILTER_ID;
		}
		if(this.moduleService.viewAdvancedQueryHash) return ADVANCED_FILTER_ID;
		if(this.moduleService.viewQueryHash) return BASIC_FILTER_ID;
		return this.selectedView?.advancedQueryHash ? ADVANCED_FILTER_ID : BASIC_FILTER_ID;
	}

}
