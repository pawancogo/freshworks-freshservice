import { inject as service } from '@ember/service';
import { InvalidError } from '@ember-data/adapter/error';
import { isUnAuthStatus } from 'freshservice/utils/common';
import ApplicationAdapter from './application';

export default class AuthResponseHandlerAdapter extends ApplicationAdapter {
	@service intl;
	@service flashMessages;

	handleResponse(status, headers, payload, requestData, params) {
		const isUnAuth = isUnAuthStatus(status, payload);
		if (isUnAuth && params && !params.isRedirectRequired) {
			// Since the current route is not same as parent module, it is always better to show error toastr, instead of force redirect to login page and disrupting the usage.
			(params.showFlashMessage !== false) && this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			return new InvalidError([{ code: payload.code, status: status }]);
		}

		return super.handleResponse(status, headers, payload, requestData);
	}
}
