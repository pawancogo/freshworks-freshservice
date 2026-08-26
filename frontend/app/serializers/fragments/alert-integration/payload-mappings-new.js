import ApplicationSerializer from '../../application';
import { transformPayloadMappingVersionToNew } from 'freshservice/utils/ams-utils';

export default class PayloadMappingsSerializer extends ApplicationSerializer {

	serialize(snapshots) {
		let json = super.serialize(...arguments);
		const isVersion2 = snapshots.record.integration.settings?.payload_mappings_version === 2;
		const modifierFn = {
			additional_info: function(json) {
				const additionalInfo = json?.additional_info?.filter( rule => {
					return rule.field_name || rule.regex || rule.source || rule.template;
				});
				additionalInfo.forEach( rule => {
					delete rule.parentKey;
					if (!isVersion2) {
						delete rule._id;
					}
				});
				if(additionalInfo?.length) {
					json.additional_info = additionalInfo;
				} else {
					delete json.additional_info;
				}
			},
			tags: function(json) {
				const tags = json.tags?.filter( rule => {
					return rule.regex || rule.source || rule.template;
				});
				if(tags?.length) {
					tags.forEach( rule => {
						delete rule.field_name;
						delete rule.parentKey;
						if (!isVersion2) {
							delete rule._id;
						}
					});
					json.tags = tags;
				} else {
					delete json.tags;
				}
			},
			others: function(json, key) {
				const rule = json[key];
				delete rule.field_name;
				delete rule.parentKey;
				if(!rule || !(rule.regex || rule.source || rule.template)) {
					delete json[key]
				}
				if (!isVersion2) {
					delete rule._id;
				}
			}
		}
		delete json.email_error_map;
		delete json.mandatory_fields;

		const changedKeys = Object.keys(json);
		changedKeys.forEach(key => {
			const keyModifierFn = modifierFn[key] || modifierFn['others'];
			keyModifierFn(json, key);
		});
		if (isVersion2) {
			json = transformPayloadMappingVersionToNew(json);
		}
		return json;
	}

	serializeAttribute(/** arguments */) {
		super.serializeAttribute(...arguments, true);
	}

}
