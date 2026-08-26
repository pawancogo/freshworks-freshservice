import deepMerge from 'deepmerge';

import { DEFAULT_ENTITY_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/default';
import { PCR_COMMON_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/pcr-common-field';

// By Default deepMerge will concat arrays but we wanted to overide source array with destination array
const overwriteMerge = (sourceArray, destinationArray) => destinationArray;

// Field config for change entity, This should extend DEFAULT_ENTITY_FILED_CONFIG so that we will get default entity field config + config specific to new change page
const NEW_CHANGE_FIELD_CONFIG = deepMerge(DEFAULT_ENTITY_FILED_CONFIG, {
		...PCR_COMMON_FIELD_CONFIG,
		'default_change_window': {
			allowNull: true,
			name: 'change_window_id',
			optionLabelPath: 'name',
			fieldOptions: {
				optionsComponent: 'ui-components/dropdown/options-component/change-window'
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
		'default_requester': {
			link: '/search/autocomplete/itil_agents'
		},
	}, { arrayMerge: overwriteMerge });

export { NEW_CHANGE_FIELD_CONFIG }
