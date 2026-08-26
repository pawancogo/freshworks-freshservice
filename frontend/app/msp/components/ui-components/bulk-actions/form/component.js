import UiComponentsBulkActionsFormComponent from 'freshservice/components/ui-components/bulk-actions/form/component';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspUiComponentsBulkActionsFormComponent extends UiComponentsBulkActionsFormComponent {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	includePrivilegedWorkspacesForAgents = true;

	@extendForMSP(EXTENSION_TYPE.CHILD)
	handleCustomValidationFailure(bulkFailedItemsHash) {
		return bulkFailedItemsHash.reduce((acc, item) => {
			if(item.code === 'violated_custom_field_client') {
				Object.entries(item.description).forEach(([key, value]) => {
					let fieldLabel = this.allFields.find(field => field.id === key)?.label;
					acc.push({
						ids: value,
						code: 'violated_custom_field_client',
						fieldName: fieldLabel,
						errorHeading: this.intl.t('fs.bulk_actions.error_heading.violated_client_validation', { field: fieldLabel }),
					});
				});
			} else if(item.code === 'violated_department_client') {
				item.fieldName = this.intl.t('fs.modules.Department');
				item.errorHeading = this.intl.t('fs.bulk_actions.error_heading.violated_client_validation', { field: item.fieldName });
				acc.push(item);
			} else {
				acc.push(item);
			}
			return acc;
		}, []);
	}
}