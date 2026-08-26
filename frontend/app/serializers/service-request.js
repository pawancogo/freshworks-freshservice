import ApplicationSerializer from './application';

import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { excludeHiddenFields } from 'freshservice/utils/business-rule-executor';
import { filterFormulaFieldsByItemId } from 'freshservice/utils/serializer-utils/serialize-custom-fields';

export default class ServiceRequestSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

	attrs = {
		attachments: {
			serialize: 'ids',
		},
		cloudAttachments: {
			serialize: 'records'
		},
		showRequestFor: {
			serialize: false
		},
		itemId: {
			serialize: false
		}
	}

	normalizeResponse(store, ModelClass, payload, id, requestName) {
		if(payload.service_request?.attachments) {
			payload.service_request.attachments = payload.service_request.attachments.map(attachment => attachment.id);
		}
		return super.normalizeResponse(store, ModelClass, payload, id, requestName);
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

		if(snapshot?.adapterOptions?.isAddChildSRRequest) { 
			json.parent_ticket_id = snapshot?.adapterOptions.ticket_id;
		}
		if(snapshot?.adapterOptions?.isAddParentSRRequest) { 
			json.child_ticket_id = snapshot?.adapterOptions.ticket_id;
		}
		json?.child_items?.forEach(child =>{
			child.attachments = child.attachments?.map(attachment => parseInt(attachment.id));
			return child;
		})

		json = excludeHiddenFields(json, snapshot.record.br_hidden_fields, 'service_request');

		// Filter out formula fields from custom_fields - Backend will compute formula values on save
		if (json.custom_fields) {
			json.custom_fields = filterFormulaFieldsByItemId(json.custom_fields, snapshot.record.itemId, this.store);
		}

		// Filter out formula fields from child items
		json?.child_items?.forEach(child => {
			if (child.custom_fields && child.service_item_id) {
				child.custom_fields = filterFormulaFieldsByItemId(child.custom_fields, child.service_item_id, this.store);
			}
		});

		return json;
	}
}
