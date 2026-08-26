import AuthResponseHandlerAdapter from './auth-response-handler';

export default class AssociatedImpactedServiceAdapter extends AuthResponseHandlerAdapter {

	urlForQuery(query) {
		const modulePlural = query.modulePlural;
		const entityId = query.entityId;
		delete query.modulePlural;
		delete query.entityId;

		if (modulePlural === 'changes') {
			return `${this.host}/${modulePlural}/${entityId}/assets?filter=impacted_services`;
		}

		return `${this.host}/${modulePlural}/${entityId}/impacted-services`;
	}

	handleResponse() {
		return super.handleResponse(...arguments, { isRedirectRequired: false });
	}
} 
