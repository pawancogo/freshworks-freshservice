import ApplicationSerializer from './application';

export default class AgentSerializer extends ApplicationSerializer {
	normalizeResponse(store, ModelClass, payload, id, requestName) {
		if (requestName === 'query' && 'group_agents' in payload) {
			payload = {
				agents: payload.group_agents,
			};
		}
		return super.normalizeResponse(store, ModelClass, payload, id, requestName);
	}
}
