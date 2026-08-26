import { DEFAULT_FIELD_CONFIG_BY_TYPE } from 'freshservice/constants/common/form-field-configs/default';

import deepMerge from 'deepmerge';

// Default field config for any entity of new form page. We need to extend DEFAULT_FIELD_CONFIG_BY_TYPE and override them
const DEFAULT_ENTITY_FILED_CONFIG = deepMerge(DEFAULT_FIELD_CONFIG_BY_TYPE, {
	'default_requester': {
		optionLabelPath: 'details',
		fieldClasses: 'requester-field',
		fieldOptions: {
			multiple: false,
			creatable: true
		}
	},
	'default_source': {
		allowNull: false,
		fieldOptions: {
			allowClear: false
		}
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
	'default_tags': {
		position: Number.POSITIVE_INFINITY,
		fieldOptions: {
			creatable: true,
			hasDefaultChoices: true
		}
	},
	'default_ticket_type': {
		allowNull: false,
		optionLabelPath: 'label',
		fieldOptions: {
			allowClear: false
		}
	},
	'custom_lookup': {
		optionLabelPath: 'value'
	},
	'custom_multi_lookup': {
		optionLabelPath: 'value'
	}
});

export { DEFAULT_ENTITY_FILED_CONFIG }
