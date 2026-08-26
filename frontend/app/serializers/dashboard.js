import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import decamelizeJson from 'freshservice/utils/decamelize-json';
import { VISIBILITY_VALUE } from 'freshservice/constants/dashboard/fields';
import { inject as service } from '@ember/service';
export default class DashboardSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	@service currentAccount;

	attrs = {
		widgets: { embedded: 'always' }
	}

	// NOTE: To avoid "My Dashboard / default dashboard" avoid ID conflict
	normalizeResponse(store, primaryModelClass, payload, id, requestType) {

		if(payload.dashboard && payload.dashboard.is_shared === false) {
			payload.dashboard.id = 'default';
		}
		else if(payload.dashboards) {
			payload.dashboards = payload.dashboards.map(model => {
				model.id = model.is_shared ? model.id : 'default';
				return model;
			});
		}

		return super.normalizeResponse(store, primaryModelClass, payload, id, requestType);
	}

	normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType) {
		if(payload.dashboard.is_shared) {
			payload.dashboard.group_id = payload.dashboard.visibility.group_id ? payload.dashboard.visibility.group_id.toString() : null;
			payload.dashboard.workspace_id = payload.dashboard.visibility.workspace_id ? payload.dashboard.visibility.workspace_id.toString() : null;
			payload.dashboard.visibility = payload.dashboard.visibility.visibility ? payload.dashboard.visibility.visibility.toString() : null;
		}

		return super.normalizeFindRecordResponse(store, primaryModelClass, payload, id, requestType);
  }

	// TODO: Customized the payload to get the desired Output. Need to clear below section once the API get finalized.
	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);

		if(snapshot.attributes().isShared !== false) {

			let visibility = {
				visibility : parseInt(snapshot.attributes().visibility),
				group_id   : snapshot.attributes().visibility === VISIBILITY_VALUE.GROUP ? parseInt(snapshot.attributes().group_id) : null,
				workspace_id : snapshot.attributes().visibility === VISIBILITY_VALUE.WORKSPACE ? parseInt(snapshot.attributes().workspace_id) : null
			}

			json.name = snapshot.attributes().name;
			json.visibility = visibility;
			delete json.group_id;
			delete json.workspace_id;
		}

		json.loaded_at = snapshot.attributes().lastModifiedSince;
		return json;
	}

	serializeHasMany(record, json, relationship) {
		super.serializeHasMany(record, json, relationship);

		// As of filtering and removing widgets if there is no change in it to avoid BE error.
		// need to find alternative solution later without polluting serializer
		// json['widgets'] = json['widgets'].filter(item => item.config_data || item._destroy);
		json['widgets'] = json['widgets'].filter(widget => Object.keys(widget).length > 1);

		if (json.widgets.length) {
			json['widgets'].map(item => {
				if(item.config_data) {
					item.config_data = decamelizeJson(item.config_data);
				}

				if (item.id) {
					item['id'] = parseInt(item.id);
				}
				return item;
			});
		} else {
			delete json.widgets;
		}
	}
}
