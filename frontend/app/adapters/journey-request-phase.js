import JourneyBaseAdapter from './journey-base';
import { HTTP_STATUS_CODES } from '../constants/http-status-codes';

export default class JourneyRequestPhaseAdapter extends JourneyBaseAdapter {
	urlForQuery(query) {
		const url = `journeys/requests/${query.journeyRequestId}/phases`;
		delete query.journeyRequestId;
    return `${this.host}/${url}`;
	}

	urlForFindRecord(id, modelName, snapshot) {
		const url = `journeys/requests/${snapshot.adapterOptions?.journeyRequestId}/phases/${id}`;
		return `${this.host}/${url}`;
	}

	handleResponse(status, headers, payload, requestData) {
		if ([HTTP_STATUS_CODES.Forbidden, HTTP_STATUS_CODES.Unauthorized, HTTP_STATUS_CODES.NotFound].includes(status)) {
			let error = new Error(payload.message);
			Object.assign(error, payload);
			error.suppressErrorFlash = true;
			return error;
		}
		return super.handleResponse(status, headers, payload, requestData);
	}

}
