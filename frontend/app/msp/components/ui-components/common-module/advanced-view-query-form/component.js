import { action, set } from '@ember/object';

import UiComponentsAdvancedViewQueryFormComponent from 'freshservice/components/ui-components/common-module/advanced-view-query-form/component';
import { MSP_AUTOCOMPLETE_CONTACT_FIELDS } from 'freshservice/msp/constants/common/form-field-configs/default';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
export default class MspUiComponentsAdvancedViewQueryFormComponent extends UiComponentsAdvancedViewQueryFormComponent {
	@action
	onWsChange(ws) {
		this.workspaceId = ws.id;
		this.fetchWorkspaceFormFieldsTask.perform();
		this.resetMSPAutocompleteFields();
		this.handleApplyFilterBtn({ disabled: false });
		this.filtersChanged = true;
	}

	resetMSPAutocompleteFields() {
		MSP_AUTOCOMPLETE_CONTACT_FIELDS.forEach((field) => {
			if (this.formModel[field]) {
				set(this.formModel, field, []);
			}
		});
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	getSelectedWorkspace(id) {
		return this.store.peekRecord('workspace', id);
	}
}
