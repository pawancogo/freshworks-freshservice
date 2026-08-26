import AdditionalItemsComponent from 'freshservice/components/module-service-request/detail/additional-items/component';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';

import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspModuleServiceRequestDetailAdditionalItemsComponent extends AdditionalItemsComponent {
   @(task(function*() {
        if (this.serviceRequest?.workspaceId) {
            // Reset component state for new workspace
            this.resetItems();
            // Load additional items for the new workspace
            yield this.getAdditionalItems.perform();
        }
    }).drop()) handleAdditionalItems;

    constructor() {
        super(...arguments);
        this.resetItems();
    }

    resetItems() {
				const childItems = this.store.peekAll('fragments/service-request/child-item');
				childItems?.forEach(item => {
					item.isNew && this.store.unloadRecord(item);
				});
        this.serviceRequest.childItems.clear();
        this.item.childItems.clear();
        this.nextPage = 1;
        this.clearSearch();
    }

		@extendForMSP(EXTENSION_TYPE.CHILD)
    formWorkspaceParams(options) {
        options.applicable_to_workspace_id = this.serviceRequest.workspaceId;
    }

		@extendForMSP(EXTENSION_TYPE.CHILD)
		@action
		onServiceRequestWSChange() {
			this.handleAdditionalItems.perform();
		}
}