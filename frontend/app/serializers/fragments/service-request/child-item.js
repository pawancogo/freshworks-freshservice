import ApplicationSerializer from '../../application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class childItem extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
  attrs = {
    copied_fields: {
      serialize: false
    }
  }
}
