import ApplicationSerializer from '../../application';
import { transformPayloadMappingVersionToNew } from 'freshservice/utils/ams-utils';

export default class PayloadMappingsSerializer extends ApplicationSerializer {

	serialize(snapshots) {
		let json = super.serialize(...arguments);
		const isVersion2 = snapshots.record.integration.settings?.payload_mappings_version === 2;

		for (const key in json) {
			const value = json[key];
			if (Array.isArray(value)) {
				json[key] = value.map(item => {
					if (!isVersion2 || item.parentKey !== 'additional_info') {
						delete item.field_name;
					} else {
						item.field_name = item.field_name || item.source;
					}
					if (!isVersion2) {
						delete item._id;
					}
					delete item.parentKey;
					return item;
				});
			} else if (typeof value === 'object' && value !== null) {
				if (!isVersion2) {
					delete value._id;
				}
				delete value.parentKey;
				delete value.field_name;
				json[key] = value;
			}
		}
		delete json.mandatory_fields;
		delete json.email_error_map;
		if (isVersion2) {
			json = transformPayloadMappingVersionToNew(json);
		}
		return json;
	}

	serializeAttribute() {
		super.serializeAttribute(...arguments, true);
	}

}
