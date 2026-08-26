import ApplicationSerializer from './application';
import { get } from '@ember/object';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';
import { getOwner } from '@ember/application';

export default class ApplicationSr extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

  serialize(snapshot) {
		let json = super.serialize(snapshot);
		json.custom_field = this.prepareCustomFieldsData(snapshot.record.customField);
    return json;
  }

  prepareCustomFieldsData(requestJson) {
    let customFieldsArray = get(this, 'store').peekAll('saas-action-field').filterBy('custom', true);
    let custom_field = {};

    customFieldsArray.forEach(customField => {
			let fieldName = get(customField, 'name');
			let fieldType = get(customField, 'domType');
      if(requestJson && (fieldName in requestJson)) {
				let serializedValue = this.serializeValueByType(requestJson[fieldName], fieldType);
        custom_field[fieldName] = serializedValue;
      }
		});
		return custom_field;
	}

	serializeValueByType(value, type){
    if (value && (type === 'number' || type == 'big_number' || type === 'decimal')){
      let transformInstance = getOwner(this).lookup('transform:number');
      return transformInstance.serialize(value);
    }
    if (type === 'url'){
      if(value && value.length > 0){
        return value
      }
      else {
        return null;
      }
    }
    if (type === 'date' && !value){
      return null;
    }
    return value;
  }

}
