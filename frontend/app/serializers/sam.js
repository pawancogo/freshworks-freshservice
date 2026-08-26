import ApplicationSerializer from './application';
import { get } from '@ember/object';
import { getOwner } from '@ember/application';
import { EmbeddedRecordsMixin } from '@ember-data/serializer/rest';

export default class Sam extends ApplicationSerializer.extend(EmbeddedRecordsMixin) {

  attrs = {
    manufacturer: {
      serialize: 'id',
      deserialize: 'records'
    },
    category: {
      serialize: 'id',
      deserialize: 'records'
		},
		userCount: {
      serialize: false
		},
		installationCount:{
      serialize: false
		},
		licenseCount:{
			serialize: false
		}
	}

  normalizeResponse(store, ModelClass, payload, id, requestName) {

    if (payload.applications) {
      payload[ModelClass.modelName] = payload.applications;
      delete payload.applications;
			// associate each sam record with async fetched software-status (belongsTo)
			payload[ModelClass.modelName].forEach((record) => {
				record['software_status_id'] = record.id;
			});
    }
    else {
      payload[ModelClass.modelName] = payload.application;

      if (payload.application.manufacturer && Object.keys(payload.application.manufacturer).length === 0) {
        payload[ModelClass.modelName]['manufacturer'] = null;
      }

      delete payload.application;
    }

    return super.normalizeResponse(store, ModelClass, payload, id, requestName);
  }

  serialize(snapshot) {

    let json = super.serialize(snapshot);

    //for new, edit and auto-fill from softwrae repository cases
    if('managed_by' in json) {
      json.managed_by_id = json.managed_by ? json.managed_by.id : null;
      delete json.managed_by;
    }

    if('manufacturer' in json) {
      json.publisher_id = json.manufacturer ? json.manufacturer.id : null;
      json.publisher_name = json.manufacturer ? json.manufacturer.name : null;
      delete json.manufacturer;
    }

    if('category' in json && json.category) {
      json.category = json.category.name ? json.category.name : json.category;
    }

    this.prepareCustomFieldsData(json);

    return json;

  }


  prepareCustomFieldsData(requestJson) {
    let customFieldsArray = get(this, 'store').peekAll('applicationField').filterBy('custom', true);
    let custom_field = requestJson.custom_field;

    customFieldsArray.forEach(customField => {
      let fieldName = get(customField, 'name');
      let fieldType = get(customField, 'domType');

      if(custom_field && (fieldName in custom_field)) {
        let serializedValue = this.serializeValueByType(custom_field[fieldName], fieldType);
        custom_field[fieldName] = serializedValue;
      }
    });
  }

  serializeValueByType(value,type){

    if (type === 'number' || type == 'big_number' || type === 'decimal'){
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
    if (type === 'dropdown_blank' && value) {
      return parseInt(value); //API takes integer for dropdown ids to save
    }
    return value;
  }

}
