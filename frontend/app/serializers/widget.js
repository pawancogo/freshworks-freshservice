import ApplicationSerializer from './application';
import { camelize } from '@ember/string';
import { getWidgetType } from 'freshservice/constants/dashboard/widget-library';

export default class WidgetSerializer extends ApplicationSerializer {
	normalize(store, fieldHash) {
		if (fieldHash.config_data) {
			// camelizing the config_data properties
			fieldHash.config_data = Object.keys(fieldHash.config_data).reduce((result, key) => ({
				...result,
				[camelize(key)]: fieldHash.config_data[key]
			}), {});
			let fragmentName = getWidgetType(fieldHash.type).name;
			fieldHash.config_data.$type = `fragments/widget-config/${fragmentName}`;
			fieldHash.config_data.label =  fieldHash.config_data.label || fieldHash.name;
		}

		return super.normalize(store, fieldHash);
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		if (snapshot.record.hasDirtyAttributes) {
			delete json.widget_data;

			if (json.config_data) {
				json['name'] = json.config_data.label;
				let taskModule = 5;
				if (parseInt(snapshot.attributes().moduleType) !== taskModule) {
					delete json.config_data.subFilterId;
				}

				delete json.config_data.$type;
				delete json.config_data.label;
			} else {
				let configHash = {};
				let configAttrs = snapshot.attributes().configData.attributes();
				configHash['filter_id'] = (configAttrs.filterId) ? configAttrs.filterId : null;

				if (configAttrs.subFilterId) {
					configHash['sub_filter_id'] = configAttrs.subFilterId;
				}
				if (configAttrs.category) {
					configHash['category'] = configAttrs.category;
				}
				if (configAttrs.group) {
					configHash['group'] = configAttrs.group;
				}
				json['config_data'] = configHash;
			}

			// As of to avoit BE error for required field adding wiget props other than config change to json from sanpshot attributes
			// need to find alternative solution later without polluting serializer
			if (json.id) {
				json['type'] = snapshot.attributes().type
				json['module_type'] = parseInt(snapshot.attributes().moduleType)
				json['height'] = snapshot.attributes().height
				json['width'] = snapshot.attributes().width
			}
		}

		return json;
	}
}
