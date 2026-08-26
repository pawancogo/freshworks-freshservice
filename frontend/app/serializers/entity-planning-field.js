import ApplicationSerializer from './application';

import { pluralize } from 'ember-inflector';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { serializeAttachments } from 'freshservice/utils/serializer-utils/serialize-attachments';

export default class EntityPlanningFieldSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		attachments: {
			serialize: 'ids',
			deserialize: 'records'
		}
	}

	setHashForId(field) {
		field.id = `${field.id}-${field.name}`;
	}

	normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.setHashForId(payload[this.key]);
		return super.normalizeCreateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType) {
		this.setHashForId(payload[this.key]);
		return super.normalizeUpdateRecordResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeQueryResponse(store, primaryModelClass, payload, id, requestType) {
		payload[pluralize(this.key)].forEach(this.setHashForId);
		return super.normalizeQueryResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeFindAllResponse(store, primaryModelClass, payload, id, requestType) {
		payload[pluralize(this.key)].forEach(this.setHashForId);
		return super.normalizeFindAllResponse(store, primaryModelClass, payload, id, requestType);
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		json = serializeAttachments(json);
		delete json.name;
		return json;
	}
}