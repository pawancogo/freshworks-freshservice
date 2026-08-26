import ApplicationSerializer from './application';

export default class Attachment extends ApplicationSerializer {
    normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		payload = {
			attachment: payload
		};
		return super.normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}
}
