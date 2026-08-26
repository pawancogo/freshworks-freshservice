import ApplicationSerializer from './application';

export default class ServiceItemSerializer extends ApplicationSerializer {
	/**
	 * Since we are using displayId for find record URLs,
	 * we are considering the displayId as ID in find record reponse alone
	 * */
	normalizeFindRecordResponse(store, ModelClass, payload, id, requestName) {
		payload.service_item.form_id = payload.service_item.id;
		payload.service_item.id = payload.service_item.display_id;
		return super.normalizeFindRecordResponse(store, ModelClass, payload, payload.service_item.display_id, requestName);
	}
}
