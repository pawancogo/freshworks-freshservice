import AmsAdminAdapter from './ams-admin-adapter';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { openUrl } from 'freshservice/utils/common';
import { InvalidError } from '@ember-data/adapter/error';

export default class AlertRule extends AmsAdminAdapter {
	handleResponse(status, headers, payload) {
		if (status === HTTP_STATUS_CODES.NotFound) {
			openUrl('404.html');
		} else if (status === HTTP_STATUS_CODES.UnprocessableEntity) {
			return new InvalidError([{ code: payload.code }]); // will be handled in the component
		} else {
			return super.handleResponse(...arguments);
		}
	}
}
