import ApplicationSerializer from './application';
export default class TableHeaderSerializer extends ApplicationSerializer {

	// Used by model.toJSON() method
	serialize(snapshot, /*options*/) {
		return snapshot.attributes();
	}

	_updatePayload(payload, module) {
		if (!payload?.headers) return;
		
		// headers wont have ids, so adding it manually (only for top level)
		payload.headers.forEach((header) => header && (header.id = header.name));

		payload[`${module}_table_headers`] = payload.headers;
		delete payload.headers;

		return payload;
	}

	normalizeFindAllResponse(store, modelClass, payload, id, requestType, { module }) {
		payload = this._updatePayload(payload, module);
		return super.normalizeFindAllResponse(store, modelClass, payload, id, requestType);
	}

	normalizeQueryResponse(store, modelClass, payload, id, requestType, { module }) {
		payload = this._updatePayload(payload, module);
		return super.normalizeQueryResponse(store, modelClass, payload, id, requestType);
	}
}