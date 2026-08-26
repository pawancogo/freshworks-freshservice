import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class RequestedDocumentSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		attachment: {
			serialize: 'id',
			deserialize: 'records'
		}
	}
}

