import { inject as service } from '@ember/service';
import AuthResponseHandlerAdapter from './auth-response-handler';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { InvalidError } from '@ember-data/adapter/error';

export default class StatusPageAdapter extends AuthResponseHandlerAdapter {
	namespace = 'status';

	pathForType = () => {
		return "pages";
	}
	
	@service router;
	@service currentAccount;
	@service flashMessages;
	@service intl;
	
	get workspaceId() {
		return this.currentAccount.currentWorkspaceId;
	}

	handleResponse(status, headers, payload) {
		if (status === HTTP_STATUS_CODES.UnprocessableEntity) {
			return this.whenValidationFailsInServer(payload);
		} else if (status === HTTP_STATUS_CODES.NotFound) {
			this.flashMessages.danger(this.intl.t('fs.errors.404.resource'));
			return new InvalidError([{ code: status }]);
		}
		return super.handleResponse(...arguments, { isRedirectRequired: this.isRequiredAuthRedirect(), showFlashMessage: true });
	}
	
	isRequiredAuthRedirect() {
		const routeName = this.router?.currentRouteName;
		const pathName = window.location.pathname;
	
		return routeName
			? routeName.startsWith('admin.status-pages')
			: pathName.includes('admin/status-pages');
	}

	// builds url for POST call 'api/v2/status_pages'
	urlForCreateRecord() {
		return `${this.host}/ws/${this.workspaceId}/status-pages`;
	}

	urlForFindAll(_modelName, snapshot) {
		const wsId = snapshot.adapterOptions?.workspaceId || this.workspaceId;
		return `${this.host}/ws/${wsId}/status-pages`;
	}
	urlForQuery(query) {
		const wsId = query.adapterOptions?.workspaceId || this.workspaceId;
		// Prevent adapterOptions from ending up in query params
		delete query.adapterOptions;
		return `${this.host}/ws/${wsId}/status-pages`;
	}
}
