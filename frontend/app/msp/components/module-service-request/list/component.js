import BaseComponent from 'freshservice/components/module-service-request/list/component';
import { action } from '@ember/object';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspModuleServiceRequestListComponent extends BaseComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	addAdditionalFilters(filterParams = {}) {
		// Call parent method first
		filterParams = super.addAdditionalFilters(filterParams);
		
		// In MSP mode, workspace_id is always 1 and we need to use applicable_to_workspace_id
		filterParams.applicable_to_workspace_id = this.args.selectedWorkspaceId ? this.args.selectedWorkspaceId : GLOBAL_WORKSPACE_DISPLAY_ID;
		filterParams.workspace_id = GLOBAL_WORKSPACE_DISPLAY_ID;

		return filterParams;
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	mostPopularItemsFilterParams() {
		let filterParams = super.mostPopularItemsFilterParams();
		filterParams.applicable_to_workspace_id = this.args.selectedWorkspaceId ? this.args.selectedWorkspaceId : GLOBAL_WORKSPACE_DISPLAY_ID;

		return filterParams;
	}

	// TODO in ITSM: FS-332919: Bug fix for Sub-Category not persisted in service catalog request page on refresh / navigation
	validateCategories() {
		if(this.categoryId) {
			const selectedCategory = this.categories?.findBy('id', this.categoryId);
			if(!selectedCategory) {
				this.args.clearRouteCategory();
				this.updateItemsContainer();
			}
		}
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	@action
	workspaceFilterUpdated() {
		super.workspaceFilterUpdated(this.validateCategories.bind(this));
		this.fetchPopularItems.perform();
	}
}
