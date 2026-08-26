import ApplicationSerializer from './application';

export default class StatusAttachmentSerializer extends ApplicationSerializer {
  modelNameFromPayloadKey(payloadKey) {
		if (payloadKey === 'attachment' || payloadKey === 'attachments') {
			return super.modelNameFromPayloadKey(`status_${payloadKey}`);
		} else {
			return super.modelNameFromPayloadKey(...arguments);
		}
	}
}
