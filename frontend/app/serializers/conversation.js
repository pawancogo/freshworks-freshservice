import ApplicationSerializer from './application';

import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class ConversationSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		attachments: {
			// serialize: 'id',
			deserialize: 'records',
			embedded: 'always'
		},
		cloudFiles: {
			deserialize: 'records'
		},
		requestedDocument: {
			deserialize: 'records'
		},
	};
}
