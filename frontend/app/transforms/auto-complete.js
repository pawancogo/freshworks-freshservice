import Transform from '@ember-data/serializer/transform';
import { isEmpty, isPresent } from '@ember/utils';
import { OBJECT_UTILS } from 'freshservice/utils/common';

/**
  @description
    * auto-complete transform is used where lookup fields or auto complete fields are rendered using DynamicFormFor Addon
    * Used to remove serializer code specific to auto-complete fields
    * Supports Multiple select autocomplete
    * Accepts same options as the addon.
  
  @param optionLabelPath
  @param optionValuePath
  
  @param valueFormat
    * Default Value: Number

  @param multiple {Boolean}
    * Default Value: false

  @param alternatePath {String}
    * Default Value: undefined
    * alternateKey will be used as the secondary option for optionValuePath. 
    * If the object does not contain optionValuePath as a key in it, 
      then the given alternateKey will be take precedence to get the value
    * Used only while serializing. Usually used if the auto-complete field creates value 
      and uses labelPath to set the new value

  @param alternateFormat {String}
    * Default Value: undefined
    * When alternatePath takes precendence, alternateFormat will be used instead of valueFormat

  @param normalizeLabelPath {String}
    * normalizeLabelPath is used to when normalizing the data which has a different label path name than the provided optionLabelPath
*/

const DEFAULT_VALUE_FORMAT = 'number';

export default class AutoComplete extends Transform {

  _getValue(data, options) {
    let value = data, format;

    if(OBJECT_UTILS.isObject(data)) {
      // give preference to id, as entity is already present
      if(isPresent(data?.id) && isEmpty(options.skipId)) {
        return +data.id;
      } else if(options.optionValuePath in data) {
        value = data[options.optionValuePath] || data['value'];
        format = options.valueFormat || DEFAULT_VALUE_FORMAT;
      }
      else {
        value = data[options.alternatePath];
        format = options.alternateFormat || options.valueFormat || DEFAULT_VALUE_FORMAT;
      }
    }

    // Formatting
    if (format === DEFAULT_VALUE_FORMAT) return +value;
    else if (format === 'string' && typeof value !== format) return value?.toString();

    return value;
  }

  serialize(deserializedData, options) {
    if (!options.multiple) {
      deserializedData = this._getValue(deserializedData, options);
    } else if (options.multiple) {
      deserializedData = deserializedData?.map(data => this._getValue(data, options));
    }

    return deserializedData;
  }

  deserialize(serializedData, options) {
    if (isEmpty(serializedData)) {
      return undefined;
    } else if (!options.multiple && options.normalizeLabelPath) {
      serializedData[options.optionLabelPath] = serializedData[options.normalizeLabelPath]?.toString();
    } else if (options.multiple && options.normalizeLabelPath && serializedData.length) {
      serializedData.forEach(data => (data[options.optionLabelPath] = data[options.normalizeLabelPath]?.toString()));
    }
    return serializedData;
  }
}