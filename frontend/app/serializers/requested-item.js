import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { filterFormulaFieldsByItemId } from 'freshservice/utils/serializer-utils/serialize-custom-fields';

export default class RequestedItemSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		attachments: {
			serialize: 'ids',
			deserialize: 'records'
		},
		cloudFiles: {
			deserialize: 'records'
		}
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);

		snapshot.record.br_validation_excludes && (json['br_validation_excludes'] = snapshot.record.br_validation_excludes);

		if (Array.isArray(json.attachment_ids)) {
			if (json.attachment_ids.length) {
				json.attachments = json.attachment_ids.map(id => parseInt(id));
			}
			delete json.attachment_ids;
		}
		if(!json.cloud_attachments?.length) {
			delete json.cloud_attachments;
		}
		
		// Filter out formula fields from custom_fields - Backend will compute formula values on save
		if (json.custom_fields) {
			const itemId = snapshot.record.itemId || snapshot.record.item?.display_id;
			json.custom_fields = filterFormulaFieldsByItemId(json.custom_fields, itemId, this.store);
		}
		
		return json;
	}
}
