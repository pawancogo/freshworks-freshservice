import ApplicationSerializer from 'freshservice/serializers/application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { KEYWORDS } from 'freshservice/constants/service-requests/common';

export default class childItem extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {
  serialize(snapshot, options) {
    let json = super.serialize(snapshot, options), sanitizedJSON = {};

    /* eslint-disable no-unused-vars */
    for(let key in json) {
      sanitizedJSON[key.replace(KEYWORDS.PREFIX,'')] = json[key];
    }

    // to send to has many relationship data in the payload in the format which BE is expecting
    snapshot.eachRelationship((key, relationship) => {
      if (relationship.kind === 'hasMany') {
        const value = snapshot.hasMany(key, { ids: true });
        if(value && value.length) {
          key = key.replace(KEYWORDS.PREFIX,'');
          sanitizedJSON[key] = value.map(e => Number(e)).filter(e => e);
        }
      }
    });
    return sanitizedJSON;
  }
}
