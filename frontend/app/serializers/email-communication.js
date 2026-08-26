import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

import { NOTIFIER_TYPES } from 'freshservice/constants/common/communication';

export default class EmailCommunication extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		attachments: {
			serialize: 'id',
			deserialize: 'records'
		}
	}

	normalizeResponse(store, ModelClass, payload, id, requestName) {
		if (payload.communications.id) {
			payload['email_communication'] = {
				id: payload.communications.id,
				...payload.communications
			}
		} else {
			payload['email_communication'] = [...payload.communications]
		}
		delete payload.communications;
		return super.normalizeResponse(store, ModelClass, payload, id, requestName);
	}

	// TODO: MIM: Create a custom transform
	serialize(snapshot) {
		let json = super.serialize(snapshot);
		let notifiers = [];
		json.notify.filter(ele => {
			let notifyObject;
			if (ele.constructor.modelName === 'agent') {
				notifyObject = { type: NOTIFIER_TYPES['agent'], id: parseInt(ele.id), address: ele.email };
			} else if (ele.constructor.modelName === 'requester') {
				notifyObject = { type: NOTIFIER_TYPES['requester'], id: parseInt(ele.id), address: ele.email };
			} else if (ele.constructor.modelName === 'group') {
				notifyObject = { type: NOTIFIER_TYPES['agent_group'], id: parseInt(ele.id), address: '' }
			} else {
				notifyObject = { type: NOTIFIER_TYPES['custom_email'], address: ele.address }
			}
			notifiers.push(notifyObject);
		});
		json.channels = [{ channel_type: json.channel_type, notifiers }]

		// TODO: MIM: To have the message as a string attribute in the model have setters
		// for description and banner_image_url and change properly update message

		json.message = (json.banner_image_url !== null && json.banner_image_url !== undefined) ? `
		<img id="banner-identifier" src="${json.banner_image_url.attachmentUrl}"
			style="width: 100%;
			aspect-ratio: 4/1; height: auto; max-height: 400px; object-position: center; object-fit: cover;" height="235"/>
      ${json.description}` : json.description;


		if ('attachment_ids' in json && (typeof json['attachment_ids'] !== 'undefined')) {
			json.attachments = json.attachment_ids.map(id => parseInt(id));
		}
		delete json.description;
		delete json.channel_type;
		delete json.notify;
		delete json.banner_image_url;
		delete json.display_id;
		delete json.attachment_ids;

		return json;
	}
}
