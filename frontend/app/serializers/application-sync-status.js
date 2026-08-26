import ApplicationSerializer from './application';

export default class ApplicationSyncStatusSerializer extends ApplicationSerializer {
	normalizeResponse(store, ModelClass, payload, id, requestName) {
		if(payload.application_sync_statuses) {
			payload.application_sync_status = payload.application_sync_statuses;
			delete payload.application_sync_statuses;
		}
		else {
			payload.application_sync_status = [
					payload.application_sync_status
			];
		}
		payload['application_sync_status'].forEach((status) => {
			status.id = +status.application_id;
		});
		return super.normalizeResponse(store, ModelClass, payload, id, requestName);
	}
}
