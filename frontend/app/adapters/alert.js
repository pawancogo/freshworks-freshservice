import AuthResponseHandlerAdapter from './auth-response-handler';
import { inject as service } from '@ember/service';
import { AMS_NAMESPACE, ITILDESK_AMS_NAMESPACE } from 'freshservice/constants/ams/common';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';

export default class Alert extends AuthResponseHandlerAdapter {
	@service router;

	get host() {
		return `${super.host}/${AMS_NAMESPACE}`
	}

	urlForQuery(query, modelName) {
		if (query.module_name && query.entity_id) {
			const entityId = query.entity_id;
			const moduleName = query.module_name;
			delete query.module_name;
			delete query.entity_id;
			return `${super.host}/${ITILDESK_AMS_NAMESPACE}/${moduleName}/${entityId}/alerts`;
		}
		return super.urlForQuery(query, modelName);
	}

	handleResponse(status, headers, payload, requestData) {
		return super.handleResponse(status, headers, payload, requestData, { isRedirectRequired: this.isRequiredAuthRedirect() });
	}

	isRequiredAuthRedirect() {
		const routeName = this.router?.currentRouteName;
		if (routeName) {
			return routeName.startsWith(EMBER_ROUTES.alerts.name);
		} else {
			const pathName = window.location.pathname;
			return pathName.includes('/a/alerts');
		}
	}
}
