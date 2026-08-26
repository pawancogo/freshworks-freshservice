import ApplicationSerializer from './application';

import { isPresent } from '@ember/utils';
import { get } from '@ember/object';
import { inject as service } from '@ember/service';
import { filterTaskFormulaFields } from 'freshservice/utils/serializer-utils/serialize-custom-fields';

export default class TaskSerializer extends ApplicationSerializer {
    @service moment;
    
    serializeValueByDomType(fieldName, fieldValue, customFieldsArray) {
        let domType = customFieldsArray.findBy('name', fieldName);
        //need to do cleanup on this
        if(!domType) return;

        domType = domType['domType'];
        if (domType === 'dropdown' && fieldValue) {
            return +fieldValue; //api needs integer value for dropdown id to save
        }
        return fieldValue;
    }

    //adding 'cf_' to each custom field as our model need it to render custom field properly in custom field fragment
    normalizeFindRecordPayload(payload) {
        if(payload.task.custom_fields) {
            let customFields = {};
            Object.keys(payload.task.custom_fields).forEach(key => {
                customFields[`cf_${key}`] = payload.task.custom_fields[key];
            })
            payload.task.custom_field = customFields;
            delete payload.task.custom_fields;
        }
    }

    /**
     * Remove 'cf_' from each custom field
     * if we try to send without removing it api will throw error
     * @param {Object} json
     */
    serializeJson(json, moduleName) {
        // eslint-disable-next-line ember/no-get -- serializer base class uses get
        let customFieldsArray = get(this, 'store').peekAll(`${moduleName}TaskField`).filterBy('custom', true);
        if(json.custom_field) {
            let customFields = {};
            Object.keys(json.custom_field).forEach(key => {
                json.custom_field[key] = this.serializeValueByDomType(key, json.custom_field[key], customFieldsArray);
                customFields[key.split("cf_")[1]] = json.custom_field[key];
            });
            json.custom_fields = filterTaskFormulaFields(customFields, customFieldsArray);
            delete json.custom_field;
        }
    }

    serialize(snapshot, moduleName) {
        let json = super.serialize(snapshot);
        let record = snapshot.record;

        this.serializeJson(json, snapshot.adapterOptions?.moduleName ?? moduleName);
        record.br_validation_excludes && (json['br_validation_excludes'] = record.br_validation_excludes);

        return json;
    }

    normalizeFindRecordResponse(store, primaryModelClass, payload) {
        this.normalizeFindRecordPayload(payload);
        return super.normalizeFindRecordResponse(...arguments);
	}

    normalizeQueryResponse(store, modelClass, payload, id, requestType) {
        let { count } = payload;
        if (isPresent(count)) {
			//	wrapping `payload.count` inside `payload.meta` so that we could read it with `.meta` on the result of store.query() call
			//	If the backend returns count inside the meta object, we can remove this code.
            payload.meta = { count };
            delete payload.count;
        }

        return super.normalizeQueryResponse(store, modelClass, payload, id, requestType);
    }

}
