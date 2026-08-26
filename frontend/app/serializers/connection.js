import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class Connection extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	serialize() {
		let json = super.serialize(...arguments);
		//below if condition is required because need not to pass meta data if it is not edited.
		if(json.org_name || json.host_name) {
			json.app_meta = {};
			if(json.host_name) {
				json.app_meta.host_name = json.host_name;
				delete json.host_name;
			} else if(json.org_name) {
				json.app_meta.org_name = json.org_name;
				delete json.org_name;
			}
		}
		return json;
	}

	normalizeMetaStructure(connection) {
		if(connection?.app_meta?.org_name) {
			connection.org_name = connection.app_meta.org_name
		} else if(connection?.app_meta?.host_name) {
			connection.host_name = connection.app_meta.host_name
		}
		if (connection?.connection_status === 'success') {
			connection.display_status = 'Active';
		} else if (connection?.connection_status === 'exception') {
			connection.display_status = 'Invalid';
		}
		delete connection.app_meta;
	}

	normalizeResponse(store, ModelClass, payload, id, requestName) {
		if(payload.connection) {
			this.normalizeMetaStructure(payload.connection);
		} else {
			payload.connections.forEach(connection => {
				this.normalizeMetaStructure(connection);
			});
		}
		return super.normalizeResponse(store, ModelClass, payload, id, requestName)
	}
}

