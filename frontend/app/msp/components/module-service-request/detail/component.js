import { reads } from 'macro-decorators';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { htmlSafe } from '@ember/template';

import ModuleServiceRequestDetailComponent from 'freshservice/components/module-service-request/detail/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspModuleServiceRequestDetailComponent extends ModuleServiceRequestDetailComponent {
	@reads('args.shouldRenderClientField') shouldRenderClientField;

	@tracked handleAdditionalItems;
	
	constructor() {
		super(...arguments);
		// Override the parent's isBundle logic for MSP
		this.isBundle = this.item.isBundle && (this.args.parentWorkspaceId || this.serviceRequest.workspaceId);
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	createSRRecord() {
		let initialData = {};
		if(this.args.parentWorkspaceId) {
			const selectedWorkspace = this.store.peekRecord('workspace', +this.args.parentWorkspaceId);
			if(selectedWorkspace?.id) {
				initialData.workspaceId = selectedWorkspace.id;
				initialData.workspace = selectedWorkspace;
			}
		}
		if(this.isAddItemRequest) {
			this.serviceRequest = this.store.createRecord('requested-item', {
				itemId: this.item.id,
				workspaceId: this.args.parentWorkspaceId
			});
		} else {
			this.serviceRequest = this.store.createRecord('service-request', {
				...initialData,
				itemId: this.item.id
			});
		}
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	@action
	onFieldChange(model, property, value, object) {
		if(property === 'workspaceId') {
			this.isBundle = this.item.isBundle;
			this.args.selectedWorkspaceId?.(value?.id || value);
		} else {
			super.onFieldChange(model, property, value, object);
		}
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	handleErrorsFromPlaceRequest(errClass) {
		const errorDetail = errClass.errors[0]?.detail;
		if(errorDetail.code === 'domain_mapped_to_another_client') {
			this.flashMessages.danger(htmlSafe(errorDetail.message));
		}
		else {
			super.handleErrorsFromPlaceRequest(errClass);
		}
	}
}
