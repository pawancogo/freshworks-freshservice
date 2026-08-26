import ApplicationAdapter from './application';
import { InvalidError } from '@ember-data/adapter/error';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';

export default class AnnouncementAdapter extends ApplicationAdapter {

	handleResponse(status, headers, payload, /*requestData*/) {

		if (status === HTTP_STATUS_CODES.BadRequest) { //400
			return new InvalidError([{status: HTTP_STATUS_CODES.BadRequest, errors: payload.errors}]);
		}

		return super.handleResponse(...arguments);
	}
}
