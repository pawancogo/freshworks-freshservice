import { setProperties } from '@ember/object';
import {
	AUTOCOMPLETE_FIELD_OPTIONS_COMPONENT_PATHS,
	AUTOCOMPLETE_LOOKUP_URLS,
	AUTOCOMPLETE_RENDER_COMPONENT_PATH,
	AUTOCOMPLETE_FIELD_OPTION_PATHS
} from 'freshservice/constants/common/autocomplete-field-constants';
import { BELONGS_TO_LOOKUP_DATA_SOURCE_MAP, GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

/**
 *
 * @param {*} field
 * @returns Return the field nature here, based on this type below configs will be changed
 * 1. Lookup url for the autocomplete control
 * 2. optionsComponent, selectedItemComponent
 * 3. optionLabelPath, optionTargetPath
 */
const fieldType = (field) => {
	if( field.isWorkspaceField ) {
		return 'workspace';
	}
	return null;
}

/**
 *
 * @param {*} field
 * @param {*} fieldOptions
 * @returns Based on the field type, optionsComponent path will return
 * Ex: if field type is workspace, optionsComponent path is 'ui-components/dropdown/workspace/select-option'
 */
const getOptionsComponentPath = (field, fieldOptions = {}) => {
	const type = fieldType(field);
	return fieldOptions.optionsComponent || AUTOCOMPLETE_FIELD_OPTIONS_COMPONENT_PATHS[type]?.optionsComponent;
}

/**
 *
 * @param {*} field
 * @param {*} fieldOptions
 * @returns Based on the field type, selectedItemComponent path will return
 * Ex: if field type is workspace, selectedItemComponent path is 'ui-components/dropdown/workspace/selected-option'
 */
const getselectedItemComponentPath = (field, fieldOptions = {}) => {
	const type = fieldType(field);
	return fieldOptions.selectedItemComponent || AUTOCOMPLETE_FIELD_OPTIONS_COMPONENT_PATHS[type]?.selectedItemComponent;
}

/**
 *
 * @param {*} field
 * @param {*} fieldOptions
 * @param {*} choices
 * @param {*} privilege
 *
 * This method will update the config required to load the autocomplete component
 */
const updateFieldConfigValues = (field, fieldOptions) => {
	setProperties(field, {
		inputType: 'render-component',
		fieldOptions: fieldOptions,
		optionLabelPath: AUTOCOMPLETE_FIELD_OPTION_PATHS[fieldType(field)]?.optionLabelPath || field.optionLabelPath,
		optionTargetPath: AUTOCOMPLETE_FIELD_OPTION_PATHS[fieldType(field)]?.optionTargetPath || field.optionTargetPath,
		link: AUTOCOMPLETE_LOOKUP_URLS[fieldType(field)]?.(field.additionalParams),
		renderInPlace: true
	});
}

/**
 *
 * @param {*} field
 * @param {*} fieldOptions
 * @returns Returns the final options by resolving correct component paths
 */
export const getFieldOptions = (field, fieldOptions = {}) => {
	return {
		...fieldOptions,
		componentPath: AUTOCOMPLETE_RENDER_COMPONENT_PATH, // this is static path which is used for any type
		optionsComponent: getOptionsComponentPath(field, fieldOptions),
		selectedItemComponent: getselectedItemComponentPath(field, fieldOptions),
	}
}

/**
 *
 * @returns Returns the field config
 *
 * 1. If TPCR, the DynamicFormFor configs will be generated using fieldMap available in field-builder
 * 2. In Some cases, the fields are already DynamicFormFor compatible configs hence fieldMap will be null
 *
 * Further updates to config will be done after getting the above proper config
 */
export const buildFBAutocompleteSchema = ({fieldMap, field, intl, config, currentAccount, fields, locationsService}) => {
	if(fieldMap) {
		return buildSchemaWithFieldMap({fieldMap, field, intl, config, currentAccount, fields, locationsService});
	}

	updateFieldConfigValues(
		field,
		getFieldOptions(field, field.fieldOptions)
	);
	return field;
}

export const buildSchemaWithFieldMap = ({fieldMap, field, intl, config, currentAccount, fields, locationsService}) => {
	let fieldConfig = fieldMap['auto-complete'](
		field,
		intl,
		{
			...config,
			placeholder: config.placeholder ? intl.t(config.placeholder) : ''
		},
		currentAccount,
		fields,
		locationsService
	);

	if(field.switchToAutocomplete) {
		fieldConfig = {
			...fieldConfig,
			switchToAutocomplete: field.switchToAutocomplete,
			isWorkspaceField: field.fieldType === 'default_workspace',
			additionalParams: field.additionalParams
		};
	}

	updateFieldConfigValues(
		fieldConfig,
		getFieldOptions(field, fieldConfig.fieldOptions)
	);
	return fieldConfig;
}

/**
 *
 * @param {*} fieldConfig
 * @param {*} field
 * @param {*} currentAccount
 * Add workspace_id queryparam for lookup autocomplete non default fields, if not already present.
 * To handle clashing field_name across workspaces.
 */
export const updateAutoCompleteFieldLinkWithWorkspaceId = (fieldConfig, field, currentAccount) => {
  if (fieldConfig.link && field.workspaceId && !field.defaultField) {
    const isUserDataSource = field.lookupConfig?.data_source in BELONGS_TO_LOOKUP_DATA_SOURCE_MAP;
	  const isMSPEnabled = currentAccount.msp;
	  const queryParam = isMSPEnabled && isUserDataSource ? 'belongs_to_workspace_id' : 'workspace_id';
	  const shouldAppendWorkspaceId = !fieldConfig.link.includes(`${queryParam}=`) && (!isMSPEnabled || field.workspaceId !== GLOBAL_WORKSPACE_DISPLAY_ID);
	  if (shouldAppendWorkspaceId) {
		  const separator = fieldConfig.link.includes('?') ? '&' : '?';
		  fieldConfig.link += `${separator}${queryParam}=${field.workspaceId}`;
			if (field.lookupConfig?.link) field.lookupConfig.link = fieldConfig.link;
	  }
  }
};

