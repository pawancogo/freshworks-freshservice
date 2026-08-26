import UiComponentsCommonModuleAdvancedViewQueryFormEntityFieldsFilterSection from 'freshservice/components/ui-components/common-module/advanced-view-query-form/entity-fields-filter-section/component';
import { tracked } from '@glimmer/tracking';
import { LOCATION_FIELDS } from 'freshservice/constants/advanced-view-query-form';
import { WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP } from 'freshservice/constants/common/form-field-configs/default';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class MspUiComponentsCommonModuleAdvancedViewQueryFormEntityFieldsFilterSection extends UiComponentsCommonModuleAdvancedViewQueryFormEntityFieldsFilterSection {
	@extendForMSP(EXTENSION_TYPE.CHILD)
	@tracked includeWorkspaceSpecificGroupAgents = true;

	constructor() {
		super(...arguments);
		this.updateFieldConfig();
	}

	processEntityFormFields(fields = []) {
		super.processEntityFormFields(fields);
		this.updateFieldConfig();
	}

	updateFieldConfig() {
		this.moduleFieldsConfigurations.forEach((fieldConfig) => {
			if (LOCATION_FIELDS.includes(fieldConfig.fieldType)) {
				Object.assign(fieldConfig, {
					optionsComponent:
						fieldConfig.optionsComponent ||
						WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECT_OPTION,
					selectedItemComponent:
						fieldConfig.selectedItemComponent ||
						WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP.SELECTED_OPTION,
					optionLabelPath: 'value',
				});
			}
		});
	}
}
