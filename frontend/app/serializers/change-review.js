import ApplicationSerializer from './application';

import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { serializeAttachments } from 'freshservice/utils/serializer-utils/serialize-attachments';

export default class ChangeReviewSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		attachments: {
			serialize: 'ids',
			deserialize: 'records'
		}
	}

	serialize(snapshot, options) {
		let json = super.serialize(snapshot, options);
		json = serializeAttachments(json);
		return json;
	}
}