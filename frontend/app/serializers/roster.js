import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class RosterSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
	
	attrs = {
		members : {
			deserialize: 'records'
		}
    }
}