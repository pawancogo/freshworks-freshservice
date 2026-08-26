import PathForProxyAdapter from 'freshservice/Class/PathForProxyAdapter';
import { run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common'
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { InvalidError } from '@ember-data/adapter/error';

export default class ServiceItemAdapter extends PathForProxyAdapter {
	namespace = 'catalog';

	@service flashMessages;
	@service intl;
	@service router;

	urlForFindRecord(id, modelName, snapshot) {
		let url = this._buildURL(modelName, id);
		if(snapshot.adapterOptions?.requestedItemId) {
			url += `?requested_item_id=${snapshot.adapterOptions.requestedItemId}`;
		} else if(snapshot.adapterOptions?.preview) {
			url += `?view=preview`;
			if(snapshot.adapterOptions?.lang) {
				url += `&lang=${snapshot.adapterOptions.lang}`
			}
		}
		return url;
	}

	handleResponse(status, headers, payload, /*requestData*/) {
		if (status >= HTTP_STATUS_CODES.InternalServerError) {         // > 500
			run.next(() => {
				this.flashMessages.clearMessages();
				let serviceUnavailableErrorText = this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(serviceUnavailableErrorText);
			});
			return new InvalidError([{ code: payload.code }]);
		} else if (status === HTTP_STATUS_CODES.NotFound) {           // 404
			let notFoundMessage = this.intl.t('fs.errors.generic_error');
			this.flashMessages.danger(notFoundMessage);
			if (this.isSRPage())
				openUrl('404.html');
			else
				return new InvalidError([{ code: status }]);
		} else if (status === HTTP_STATUS_CODES.UnprocessableEntity) { // 422
			return new InvalidError([{ code: payload.code }]);
		} else if (status === HTTP_STATUS_CODES.Forbidden) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			return new InvalidError([{ code: payload.code, ignoreMessage: true }]);
		} else {
			return super.handleResponse(...arguments);
		}
	}

	isSRPage() {
		const routeName = this.router?.currentRouteName;
		if (routeName) {
			return routeName.startsWith('catalog.request-items');
		} else {
			const pathName = window.location.pathname;
			return pathName.includes('/a/catalog');
		}
	}

}
