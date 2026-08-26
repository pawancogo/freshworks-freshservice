import ApplicationAdapter from './application';
import { inject as service } from '@ember/service';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { InvalidError } from '@ember-data/adapter/error';

export default class OnboardingRequestAdapter extends ApplicationAdapter {
	@service('request-header') requestHeaderService;

	get headers() {
		return this.requestHeaderService.headers;
	}

	ajaxOptions(url, type, options) {
		let hash = super.ajaxOptions(url, type, options);
		if (type !== 'GET') {
			hash.headers = { ...hash.headers, ...this.headers };
		}
		return hash;
	}

	handleResponse(status, headers, payload, /*requestData*/) {
		if ([HTTP_STATUS_CODES.UnprocessableEntity, HTTP_STATUS_CODES.InternalServerError, HTTP_STATUS_CODES.Forbidden ].includes(status)) {
			if (payload?.code) {
				return new InvalidError([{ code: payload.code, message: payload?.message }]);
			} else if (payload?.errors?.length) {
				let error = payload.errors[0];
				return new InvalidError([{ code: error.code, message: error?.message }]);
			}
			return new InvalidError([payload]);
		} else {
			return super.handleResponse(...arguments);
		}
	}
}
