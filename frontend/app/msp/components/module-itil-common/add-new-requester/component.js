import ModuleItilCommonAddNewRequesterComponent from 'freshservice/components/module-itil-common/add-new-requester/component';
import { getAutocompleteSearchUrl } from 'freshservice/utils/workspace';
import { deepCloneNestedObject } from 'freshservice/utils/common';
// eslint-disable-next-line ember/no-computed-properties-in-native-classes
import { computed, set } from '@ember/object';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';
export default class MSPModuleItilCommonAddNewRequesterComponent extends ModuleItilCommonAddNewRequesterComponent {

	@extendForMSP(EXTENSION_TYPE.CHILD)
	// eslint-disable-next-line ember/computed-property-getters
	@computed('formSchema.fields.@each.editable', 'modelSchema.workspaceId')
	get updatedFormSchema() {

		// eslint-disable-next-line ember/no-side-effects
		set(this, 'formSchema', deepCloneNestedObject(this.formSchema))
		// eslint-disable-next-line ember/no-side-effects
		this.customizeFormSchema();
		return this.formSchema;
		// dynamic-form-for updates its model only on deep coping,
		// need to revisit the logic to find better approach to handle the case when we have big fieldSchema
	}

	@extendForMSP(EXTENSION_TYPE.CHILD)
	get shouldAppendWorkspaceField() {
		return true;
	}

	customizeFormSchema() {
		const departmentField = this.formSchema?.fields?.find(field => field.name === 'departmentId');
		if(departmentField) {
			departmentField.link = getAutocompleteSearchUrl({
				workspaceId: this.modelSchema.workspaceId,
				module: this.module,
				path: 'search/autocomplete/departments',
				setHost: true,
				currentAccount: this.currentAccount,
			})
		}
	}
}
