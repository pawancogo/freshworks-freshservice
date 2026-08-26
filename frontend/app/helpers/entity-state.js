import Helper from '@ember/component/helper';

import { isEmpty, isPresent } from '@ember/utils';
import { isObjectEmpty } from 'freshservice/utils/common';

import { ENTITY_STATES } from 'freshservice/constants/modules';

export default class EntityState extends Helper {
	compute([entityName, entity]) {
		if(isEmpty(entityName) || isEmpty(entity) || isObjectEmpty(entity?.stats)) throw 'entityName, entity & entity.stats must be passed/present';

		const entityStates = ENTITY_STATES[entityName];
		const { closed_at, status_updated_at, resolved_at, agent_responded_at, requester_responded_at } = entity.stats;

		if (isPresent(closed_at) && isPresent(status_updated_at) && status_updated_at > closed_at) {
			if(isPresent(resolved_at) && resolved_at > closed_at) return { state: entityStates['resolved_at'] };
			if(isEmpty(agent_responded_at)) return { state: entityStates['created_at'] };
			return { state: entityStates['agent_responded_at'], agent: true };
		}

		if(isPresent(closed_at)) return { state: entityStates['closed_at'] };

		if (isPresent(resolved_at) && isPresent(status_updated_at) && status_updated_at > resolved_at) {
			if(isEmpty(agent_responded_at)) return { state: entityStates['created_at'] };
			return { state: entityStates['agent_responded_at'], agent: true };
		}

		if(isPresent(resolved_at)) return { state: entityStates['resolved_at'] };

		if(isPresent(requester_responded_at) && isPresent(agent_responded_at) && requester_responded_at > agent_responded_at) {
			return { state: entityStates['requester_responded_at'], requester: true };
		}

		if(isPresent(agent_responded_at)) return { state: entityStates['agent_responded_at'], agent: true };

		return { state: entityStates['created_at'] };
	}
}
