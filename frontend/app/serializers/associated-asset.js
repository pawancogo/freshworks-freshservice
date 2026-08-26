import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class AssociatedAsset extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

    attrs = {
        configItem: {
            serialize: 'id',
			deserialize: 'records'
        }
    }
}