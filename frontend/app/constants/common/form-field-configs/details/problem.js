import { DEFAULT_ENTITY_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/details/default';

import deepMerge from 'deepmerge';

// Field config for problem entity, This should extend DEFAULT_ENTITY_FILED_CONFIG so that we will get default entity field config + config specific to new ticket page
const PROBLEM_DETAILS_FIELD_CONFIG = deepMerge(DEFAULT_ENTITY_FIELD_CONFIG, {
	'default_planned_effort': {
		placeholder: 'fs.common.effort_placeholder',
	}
});

export { PROBLEM_DETAILS_FIELD_CONFIG }
