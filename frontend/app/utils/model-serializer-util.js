import { get } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { underscore } from '@ember/string';
import { OBJECT_UTILS } from 'freshservice/utils/common';

const SERIALIZE_MODEL_TO_UNEDERSCORED_OBJECT = (record, moment) => {
  let data = {};
  if (record && Object.keys(record).length > 0) {
    record.eachAttribute((name, meta) => {
      let type = get(meta, 'type');
      let isFragment = get(meta, 'isFragment');
      let key = underscore(name);
      let value = get(record, name);
      if (type === 'raw') return;
      if (['date','iso-date'].includes(type) && value) {
        value = moment.moment(value).format();
      }
      if (isFragment) {
        value = SERIALIZE_MODEL_TO_UNEDERSCORED_OBJECT(value, moment);
      }
      data[key] = value ? value : null;
    });
  }
  return data;
}

const handleAutoCompleteField = (json, key, { alternativeKey }) => {
  if(isEmpty(json[key])) {
    // value is null
    delete json[key];
  } else {
    if(OBJECT_UTILS.isObject(json[key])) {
      // new user - string only
      json[alternativeKey] = json[key]?.details;
      delete json[key];
    } else if(isNaN(Number(json[key]))) {
      // new user - string only
      // when lookupprefetchurl is used
      json[alternativeKey] = json[key];
      delete json[key];
    }
  }
}

const extractFromAutoCompleteField = (json, { key, searchKey, type }) => {
  let data;
  switch(type) {
    // replaces duplicate emails and extract's email from "Test <test@test.com>"
    case 'email':
      data = json[key] || [];
      data = [...new Set(data.map((data) => {
        let extractedValue = data[searchKey].trim().match('<(.*)>');
        return isEmpty(extractedValue) ? data[searchKey] : extractedValue[1];
      }))];
      break;
  }

  if(json[key]) {
    json[key] = data;
  }
}

export { SERIALIZE_MODEL_TO_UNEDERSCORED_OBJECT, handleAutoCompleteField, extractFromAutoCompleteField };