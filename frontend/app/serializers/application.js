// TODO
// - [ ] Need to write test cases with various model attributes and relationship types.

import { ActiveModelSerializer } from 'active-model-adapter';
import { merge } from '@ember/polyfills';

export default class Application extends ActiveModelSerializer {
  serialize() {
    let json = super.serialize(...arguments);
    if (!arguments[0]) {
      this._typeNormalizeJson(json);
    }
    return json;
  }

  // NOTE: To have relationship id transform as integer
  // TODO: We are having lot of attributes in our models that are having blank attr()
  // Need to convert them either as attr('number') or belongsTo('')
  // and convert the integer in serializeBelongsTo for the relationships.
  // https://github.com/emberjs/data/issues/4166
  _typeNormalizeJson(json) {
    Object.keys(json).forEach((k) => {
      let v = json[k];
      if ((k.endsWith('_id') || k.endsWith('_ids') || k == 'id') && v && v !== 'null') {
        json[k] = this._typeNormalize(v);
      }
    });
  }

  _typeNormalize(value) {
    if (value instanceof Array) {
      return value.map((item) => {
        return parseInt(item);
      });
    } else {
      return parseInt(value);
    }
  }

  // normalizeResponse(store, ModelClass, payload, id, requestName) {
  //   if(payload.data){
  //     if(payload.data.applications){
  //       payload[ModelClass.modelName] = payload.data.applications;
  //       payload.meta = payload.data.meta;
  //     }else{
  //       payload[ModelClass.modelName] = payload.data.application;
  //     }
  //   }
  //   delete payload.data;
  // 	return this._super(store, ModelClass, payload, id, requestName);
  // },
  serializeAttribute(snapshot, json, key, attribute, allowUnchanged = false) {
    // do not serialize the attribute!
    if (allowUnchanged || this._shouldSerialize(snapshot, key, attribute)) {
      super.serializeAttribute(...arguments);
    }
  }

  serializeBelongsTo(snapshot, json, relationship, allowUnchanged = false) {
    if (allowUnchanged || this._shouldSerialize(snapshot, relationship.key, relationship)) {
      super.serializeBelongsTo(...arguments);
    }
  }

  serializeHasMany(snapshot, json, relationship, allowUnchanged = false) {
    if (allowUnchanged || this._shouldSerialize(snapshot, relationship.key, relationship)) {
      super.serializeHasMany(...arguments);
    }
  }

  // We can now set a property 'readOnly' within the model Attribute
  // itself to ignore its content when sending back to the create or update API
  _shouldSerialize(snapshot, key, item) {
    return (snapshot.changedAttributes()[key] && !(item.options && item.options.readOnly));
  }

  serializeIntoHash(hash, type, record, options) {
    merge(hash, this.serialize(record, options));
  }
}
