import Component from '@glimmer/component';
import { hookDynamicBannerBasedCalc } from 'freshservice/utils/common';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class ServiceRequestListMain extends Component {
	@service store;
	@service currentAccount;

	get isCategoryHierarchyAllowed() {
		return this.currentAccount.hasTempFeature('itsm_category_hierarchy');
	}

	get shouldShowEmptySearchState() {
		return !this.args.isSearchRunning && !this.args.showOtherCategoryResults;
	}

	get shouldShowEmptyItemState() {
		//Show empty state when there are no items in the list and no search term is provided in the flag enabled case
		return this.isCategoryHierarchyAllowed && this.shouldShowEmptySearchState && !this.args.search;
	}

	@action
	onSearchInputInsert() {
		if(!this.args.sliderView) {
			const searchInput = document.querySelector('.search-container');
			// "quick actions" area present in MSP mode only.
			const quickActions = document.querySelector('#catalog-list-container .catalog-list-quick-actions');
			if(quickActions) {
				hookDynamicBannerBasedCalc([{
					el: searchInput,
					dependencies: [{
						el: quickActions
					}],
				}]);
			} else {
				hookDynamicBannerBasedCalc(searchInput);
			}
		}
	}

}
