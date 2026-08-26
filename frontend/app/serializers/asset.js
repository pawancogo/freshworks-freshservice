import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class Asset extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

    attrs = {
        department: {
            // serialize: 'id',
			deserialize: 'records'
        },
        user: {
            deserialize: 'records'
        }
    }
}