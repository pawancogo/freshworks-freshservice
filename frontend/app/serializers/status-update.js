import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class StatusUpdateSerializer extends ApplicationSerializer.extend(
	EmbeddedRecordsMixin
) {
	attrs = {
		status: {
			serialize: 'id',
			deserialize: 'records',
		}
	};
	
	modelNameFromPayloadKey(payloadKey) {
		if (payloadKey === 'incident_updates' || payloadKey === 'incident_update') {
			return super.modelNameFromPayloadKey(payloadKey.replace('incident', 'status'));
		}
		if(payloadKey === 'maintenance_update' || payloadKey === 'maintenance_updates' ) {
			return super.modelNameFromPayloadKey(payloadKey.replace('maintenance', 'status'));
		}
		return super.modelNameFromPayloadKey(...arguments);
		
	}

}
