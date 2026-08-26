import ApplicationSerializer from '../application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class StatusPageWidgetSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		updatedBy: {
			deserialize: 'records',
		}
	};

	modelNameFromPayloadKey(payloadKey) {
		if (payloadKey === 'widget' || payloadKey === 'widgets') {
			return super.modelNameFromPayloadKey(`status-page/${payloadKey}`);
		} else {
			return super.modelNameFromPayloadKey(...arguments);
		}
	}
}
