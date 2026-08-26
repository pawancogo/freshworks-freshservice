import ApplicationSerializer from '../application';
export default class LimitSerializer extends ApplicationSerializer {
	primaryKey = 'type';
	
  normalizeArrayResponse(store, primaryModelClass, payload, id, requestType) {
		return super.normalizeArrayResponse(
			store,
			primaryModelClass,
			{ data: payload },
			id,
			requestType
		);
	}

	modelNameFromPayloadKey() {
		return super.modelNameFromPayloadKey('status-page/limits');
	}
}
