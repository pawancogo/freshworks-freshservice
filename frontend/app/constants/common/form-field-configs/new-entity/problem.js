import deepMerge from 'deepmerge';

import { DEFAULT_ENTITY_FILED_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/default';
import { PCR_COMMON_FIELD_CONFIG } from 'freshservice/constants/common/form-field-configs/new-entity/pcr-common-field';

// By Default deepMerge will concat arrays but we wanted to overide source array with destination array
const overwriteMerge = (sourceArray, destinationArray) => destinationArray;

// Field config for Problem entity, This should extend DEFAULT_ENTITY_FILED_CONFIG so that we will get default entity field config + config specific to new problem page
const NEW_PROBLEM_FIELD_CONFIG = (momentService, currentAccount) => {
	let overrideConfig = deepMerge(DEFAULT_ENTITY_FILED_CONFIG, {
		...PCR_COMMON_FIELD_CONFIG,
		'default_requester': {
			link: currentAccount.hasTempFeature('agent_cannot_add_requester')? '/search/autocomplete/requesters' : '/search/autocomplete/itil_agents'
		}
	}, { arrayMerge: overwriteMerge });

	// adding default_due_by here to avoid deepmerge, deepmerge is removing the prototype chain of moment.js making its methods undefined
	overrideConfig['default_due_by'] = {
		fieldOptions: {
			minDate: momentService.moment().add(-1, 'days')
		}
	}

	return overrideConfig;
}

export { NEW_PROBLEM_FIELD_CONFIG }
