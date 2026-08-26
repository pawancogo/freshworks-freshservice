import { FROALA_TOOLBAR_OPTIONS_DEFAULT } from 'freshservice/constants/froala-editor/default';
import { set } from '@ember/object';

// This is the default field config for any type of the field, set the properties in this config which are common to all field types
const DEFAULT_FIELD_CONFIG_FOR_ANY_TYPE = {
	allowNull: true,
	optionValuePath: 'id',
	removeDefaultPrefixForCustomFields: false
}

// Default fields configuration based on field type, We can override this config in particular page level field config file if necessary
const DEFAULT_FIELD_CONFIG_BY_TYPE = {
	'default_workspace': {
		optionLabelPath: 'name',
		allowNull: false,
		placeholder: 'fs.common.placeholders.workspace',
		fieldOptions: {
			allowClear: false,
			optionsComponent: 'ui-components/dropdown/workspace/select-option',
			selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
		}
	},
	'default_requester': {
		optionLabelPath: 'label',
		fieldOptions: {
			multiple: true,
			creatable: false
		}
	},
	'default_status': {
		allowNull: false,
		fieldOptions: {
			allowClear: false
		}
	},
	'default_priority': {
		allowNull: false,
		fieldClasses: 'priority-field',
		fieldOptions: {
			allowClear: false,
			optionsComponent: 'form-fields/priority-field/select-option',
			selectedItemComponent: 'form-fields/priority-field/selected-option'
		}
	},
	'default_description': {
		fieldClasses: 'description-field',
		fieldOptions: {
			richText: true,
			...FROALA_TOOLBAR_OPTIONS_DEFAULT.fieldOptions
		}
	},
	'default_tags': {
		fieldOptions: {
			multiple: true
		}
	},
	'custom_lookup': {
		customLookup: true,
		fieldOptions: {
			multiple: false,
			creatable: false,
			allowClear: true
		}
	},
	'custom_multi_lookup': {
		customLookup: true,
		fieldOptions: {
			multiple: true,
			creatable: false,
			allowClear: true
		}
	}
}

//	@param{skipLocationLookupLinkFromConfig} is used to change the lookup API and use the API from config
const setLocationConfigForAutoComplete = (
	field,
	config,
	skipLocationCheck = false,
	ignoreLocationConfigUpdate = false
) => {
	if (ignoreLocationConfigUpdate) {
		return;
	}

	const useSearchAutoComplete = config?.useLocationAutoCompleteAPI ?? false;
	const isLocationLookup =
		field.lookupConfig?.data_source &&
		LOOKUP_DATA_SOURCE_MAP[field.lookupConfig.data_source] === 'locations';

	/* Location lookup API is used in MSP mode to get the locations autocomplete results without the hierarchy
		Hence we dont have to use the options component which supports hierarchy 
		The list of locations is returned in the results key to accomodate these changes below config changes are done.
	*/
	if (isLocationLookup && useSearchAutoComplete) {
		set(config, 'optionTargetPath', 'results');
		set(config, 'optionLabelPath', 'name');
		set(config, 'optionValuePath', 'id');

		const newFieldOptions = { 
			...config.fieldOptions,
			multiple: config?.fieldOptions?.multiple ?? (field.fieldType === 'custom_multi_select_dropdown'),
		}
		set(config, 'fieldOptions', newFieldOptions);
		
		return;
	}

	if (isLocationLookup || skipLocationCheck) {

		if(config.optionLabelPath !== 'name') {
			set(config, 'optionLabelPath', 'name');
		}

		set(config, 'optionTargetPath', 'locations');
		set(config, 'link', config.locationLookupApiLink);
		set(config, 'customLookup', true);

		if (!config.fieldOptions) config['fieldOptions'] = { allowClear: true }
		const newFieldOptions = { 
			...config.fieldOptions,
			hasDefaultChoices: true,
			searchEnabled: true,
			multiple: config.fieldOptions.multiple ?? (field.fieldType === 'custom_multi_select_dropdown'),
			optionsComponent: 'ui-components/dropdown/location'
		}
		set(config, 'fieldOptions', newFieldOptions);
	}
}

// lookup field data source 'key - label' map
const LOOKUP_DATA_SOURCE_MAP = {
	1: 'locations',
	2: 'requesters',
	3: 'agents',
	5: 'users'
}

// Extended lookup data source map to include departments to avoid impacts on existing code
const LOOKUP_DATA_SOURCE_MAP_WITH_DEPARTMENTS = {
	...LOOKUP_DATA_SOURCE_MAP,
	6: 'departments'
}

const WORKSPACE_FIELD_ADDITIONAL_CONFIG = {
	optionValuePath: 'id',
	optionLabelPath: 'name',
	fieldOptions: {
		optionsComponent: 'ui-components/dropdown/workspace/select-option',
		selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
	}
};

const WORKSPACE_FIELD = {
	name: 'workspaceId',
	label: 'fs.common.workspace',
	placeholder: 'fs.common.placeholders.workspace',
	inputType: 'power-select-field',
	required: true,
	editable: true,
	renderInPlace: true,
	...WORKSPACE_FIELD_ADDITIONAL_CONFIG
};

const WORKSPACE_FILTER_FIELD = {
	name: 'workspace_id',
	selectType: 'select',
	remote: false,
	default: true,
	fieldType: 'dropdown',
	dataSelectorKey: 'id',
	...WORKSPACE_FIELD_ADDITIONAL_CONFIG.fieldOptions
};

const ALL_WORKSPACES_OPTION = {
	id: '-1',
	name: 'fs.common.all_workspaces',
	workspaceLogo: '/a/assets/images/workspace/all-workspaces.svg'
};

const WORKSPACE_DEFAULT_FILTER = { condition: 'workspace_id', operator: 'is_in', value: '-1' };

const WORKSPACE_PRIMARY_FILTER = { condition: 'workspace_id', operator: 'is', value: 2, type: 'default' };

const WORKSPACE_GLOBAL_FILTER = { condition: 'workspace_id', operator: 'is', value: 1, type: 'default' };

const LOCATION_LOOKUP_SOURCE_ID = 1;
const LOCATION_LOOKUP_API = 'locations/hierarchy_list'

const REQUESTER_AUTOCOMPLETE_FIELD_MAP = 'ui-components/dropdown/requester-autocomplete';

const WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP = {
	SELECT_OPTION: 'ui-components/dropdown/with-workspace-name/select-option',
	SELECTED_OPTION: 'ui-components/dropdown/with-workspace-name/selected-option'
};

export {
	DEFAULT_FIELD_CONFIG_FOR_ANY_TYPE,
	DEFAULT_FIELD_CONFIG_BY_TYPE,
	setLocationConfigForAutoComplete,
	LOOKUP_DATA_SOURCE_MAP,
	LOOKUP_DATA_SOURCE_MAP_WITH_DEPARTMENTS,
	LOCATION_LOOKUP_SOURCE_ID,
	LOCATION_LOOKUP_API,
	WORKSPACE_FIELD_ADDITIONAL_CONFIG,
	WORKSPACE_FIELD,
	WORKSPACE_FILTER_FIELD,
	ALL_WORKSPACES_OPTION,
	WORKSPACE_DEFAULT_FILTER,
	WORKSPACE_PRIMARY_FILTER,
	WORKSPACE_GLOBAL_FILTER,
	REQUESTER_AUTOCOMPLETE_FIELD_MAP,
	WITH_WORKSPACE_NAME_COMPONENT_FIELD_MAP
}
