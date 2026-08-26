import { DEFAULT_FIELD_CONFIG_BY_TYPE } from 'freshservice/constants/common/form-field-configs/default';

import deepMerge from 'deepmerge';

// Default field config for any entity of new form page. We need to extend DEFAULT_FIELD_CONFIG_BY_TYPE and override them
const DEFAULT_ENTITY_FIELD_CONFIG = deepMerge(DEFAULT_FIELD_CONFIG_BY_TYPE, {
	'default_source': {
		allowNull: false,
		fieldOptions: {
			allowClear: false
		}
	},
	'default_priority': {
		fieldClasses: 'priority-field'
	},
	'default_urgency': {
		allowNull: false,
		fieldOptions: {
			allowClear: false
		}
	},
	'default_impact': {
		allowNull: false,
		fieldOptions: {
			allowClear: false
		}
	},
	'default_change_type': {
		allowNull: false,
		fieldOptions: {
			allowClear: false
		}
	},
	'default_risk': {
		allowNull: false,
		fieldOptions: {
			allowClear: false
		}
	},
	'default_tags': {
		fieldOptions: {
			creatable: true,
			hasDefaultChoices: true
		}
	},
	'custom_lookup': {
		optionLabelPath: 'value'
	},
	'custom_multi_lookup': {
		optionLabelPath: 'value'
	}
});

export { DEFAULT_ENTITY_FIELD_CONFIG }
