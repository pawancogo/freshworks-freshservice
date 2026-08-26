import ApplicationSerializer from './application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class AssociatedImpactedServiceSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
  attrs = {
    service: {
      serialize: 'id',
      deserialize: 'records'
    }
  }
}
