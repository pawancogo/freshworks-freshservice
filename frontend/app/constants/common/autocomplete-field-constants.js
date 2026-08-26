const AUTOCOMPLETE_LOOKUP_URLS = {
	workspace: (args) => {
		let baseURL = '/search/autocomplete/workspaces';
		if (args && Object.keys(args).length > 0) {
			const queryParams = new URLSearchParams(args).toString();
			baseURL += `?${queryParams}`;
		}
		return baseURL;
	}
};

const AUTOCOMPLETE_RENDER_COMPONENT_PATH = 'form-fields/autocomplete-control-model';

const AUTOCOMPLETE_FIELD_OPTIONS_COMPONENT_PATHS = {
	'workspace': {
		optionsComponent: 'ui-components/dropdown/workspace/select-option',
		selectedItemComponent: 'ui-components/dropdown/workspace/selected-option'
	}
};

const AUTOCOMPLETE_FIELD_OPTION_PATHS = {
	'workspace': {
		optionLabelPath: 'name',
		optionTargetPath: 'results'
	}
};

export {
	AUTOCOMPLETE_LOOKUP_URLS,
	AUTOCOMPLETE_RENDER_COMPONENT_PATH,
	AUTOCOMPLETE_FIELD_OPTIONS_COMPONENT_PATHS,
	AUTOCOMPLETE_FIELD_OPTION_PATHS
};
