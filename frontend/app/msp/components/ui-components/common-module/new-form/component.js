import UiComponentsCommonModuleNewFormComponent from 'freshservice/components/ui-components/common-module/new-form/component';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { CUSTOM_FIELDS_PREFIX } from 'freshservice/constants/common/form-callbacks/new-entity';
import { action, set } from '@ember/object';

export default class MSPUiComponentsCommonModuleNewFormComponent extends UiComponentsCommonModuleNewFormComponent {
	updatedFieldsForRelatedTickets(schema) {
		let workspaceField = schema.fields.find(
			(field) => field.name === 'workspace_id'
		);

		if (workspaceField) {
			workspaceField.editable = false;
		}
	}

	onWorkspaceUpdatedCallback(model) {
		// Reset all the client specific fields
		if (this.config.module === 'ticket') {
			this.formFieldUpdate(model, 'requesterId', null);
			this.formFieldUpdate(model, 'departmentId', undefined);
			if(+this.selectedTemplate?.workspace?.id === +GLOBAL_WORKSPACE_DISPLAY_ID) {
				const customFields = this.formSchema.fields.filter(field => field.defaultField === false);
				customFields.forEach(field => {
					const fieldName = field.name?.replace(CUSTOM_FIELDS_PREFIX, '');
					if (!this.selectedTemplateData?.customFields?.[fieldName]) {
						this.formFieldUpdate(model, fieldName, undefined);
					}
				});
			} else {
				this.formFieldUpdate(model, 'customFields', {});
			}
		}
	}

	@action
	onTemplateSelected(templateSelectionData) {
		const { entityData: updatedTicketModel } = templateSelectionData;

		if (this.parentTicket) {
			set(updatedTicketModel, 'workspaceId', this.parentTicket.workspaceId);
		}
		super.onTemplateSelected(templateSelectionData);
	}

	get getWsInfo() {
		return { showWsInfo: false, wsInfoText: '' };
	}
}
