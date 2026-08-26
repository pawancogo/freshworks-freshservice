import ApplicationSerializer from 'freshservice/serializers/application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class InitiatorDataSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

}
