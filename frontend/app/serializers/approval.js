import ApplicationSerializer from "./application";
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class ApprovalSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	attrs = {
		member: {
			deserialize: 'records'
		},
		user: {
			deserialize: 'records'
		},
		emailContent: {
			serialize: false
		}
	};
}
