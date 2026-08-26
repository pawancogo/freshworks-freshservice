import ApplicationSerializer from 'freshservice/serializers/application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class CustomFieldBaseSerializer extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

  serialize(snapshot, options) {
    let json = super.serialize(snapshot, options);

    // For attachment field, we need to send attachment ids in request DTO to server
    snapshot.eachRelationship((key, relationship) => {
      if (relationship.kind === 'hasMany') {
        const value = snapshot.hasMany(key, { ids: true });
        if(value && value.length) {
          const validIds = value.filter((id) => id !== null);
          json[key] = validIds;
        } else {
          json[key] = null;
        }
      }
    });

    return json;
  }

}
