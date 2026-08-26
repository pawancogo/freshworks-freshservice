import ApplicationSerializer from '../application';

export default class DisruptionStatusSerializer extends ApplicationSerializer {

	normalizeResponse(store, primaryModelClass, payload, id, requestType) {
		// If payload is an array, wrap it in an object with the expected key
		if (Array.isArray(payload)) {
			payload = { statuses: payload };
		}
		return super.normalizeResponse(store, primaryModelClass, payload, id, requestType);
	}

	modelNameFromPayloadKey() {
		return super.modelNameFromPayloadKey(
			`status-page/disruption-statuses`
		);
	}
}