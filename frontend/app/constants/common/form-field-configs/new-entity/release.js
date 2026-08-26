import deepMerge from 'deepmerge';

import { DEFAULT_ENTITY_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/default';
import { PCR_COMMON_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/pcr-common-field';

// By Default deepMerge will concat arrays but we wanted to overide source array with destination array
const overwriteMerge = (sourceArray, destinationArray) => destinationArray;

// Field config for change entity, This should extend DEFAULT_ENTITY_FILED_CONFIG so that we will get default entity field config + config specific to new change page
const NEW_RELEASE_FIELD_CONFIG = deepMerge(DEFAULT_ENTITY_FILED_CONFIG, {
		...PCR_COMMON_FIELD_CONFIG,
		'default_release_type': {
			allowNull: false,
			fieldOptions: {
				allowClear: false
			}
		}
	}, { arrayMerge: overwriteMerge });

export { NEW_RELEASE_FIELD_CONFIG }
