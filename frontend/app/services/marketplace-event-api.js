/*
* This service is needed to manipulate marketplace event related data.
* Instedad of doing event data manipulation in the component, we've moved all the logic in this service.
*/

import Service, { inject as service } from '@ember/service';
import { underscore } from '@ember/string';
import { isArray } from '@ember/array';
import { MarketplaceConstants } from 'freshservice/constants/marketplace-util';
import { MarketplaceDataConst } from 'freshservice/constants/marketplace-data-util';
import { CUSTOM_FIELDS_PREFIX } from 'freshservice/constants/common/form-callbacks/new-entity';
import TimeUtil from 'freshservice/utils/time-util';

export default class MarketplaceEventApiService extends Service {

  @service moment;
  @service store;

  /*
  * this method captures the dirty fields of default properties for propertiesUpdated event
  */
  preparePropertyUpdates(modelSchema, departmentIdNameMap) {
    let updatedProperties = {};
    let changedAttributes = modelSchema.changedAttributes();
    delete changedAttributes['customFields'];
    let fieldsMap = MarketplaceConstants.MARKETPLACE_EVENT_API.TICKETS_FIELDS_MAP;
    let propertyMap = MarketplaceConstants.MARKETPLACE_EVENT_API.TICKETS_PROPERTY_MAP;
    let property;
    for (property in changedAttributes) {
      let name = '';
      let value = changedAttributes[property][1] || '';
      if (!value) {
        /*
        *  This logic is for department, gropu and agnet property when they are empty.
        *  It displays "--"" as name which comes from ember form. Hence when value is not present hardcoding the name as "--" and value as ''
        */
        name = '--';
        value = '';
      } else if (property == 'responderId') {
        name = this.store.peekRecord(fieldsMap[property], value)['displayName'];
      } else if (property == 'groupId') {
        name = this.store.peekRecord(fieldsMap[property], value)['name'];
      } else if (property == 'type') {
        name = value;
      } else if (property == 'tags') {
        value = value.map(v => v.value).toString();
      } else if (property == 'departmentId') {
        name = departmentIdNameMap[value];
      } else {
        name = fieldsMap[property] ? modelSchema[fieldsMap[property]] : '';
      }
      updatedProperties[propertyMap[property] || property] = { 'name': name, 'value': value.toString() };
    }
    return updatedProperties;
  }

  // this method prepares change event data.
  marketplaceData(oldVal, newVal) {
    return {
      old: oldVal?.toString(),
      new: newVal?.toString()
    };
  }

  /*
  * this method does manipulation of change event data.
  */
  prepareEventData(property, newValue, oldValue, formSchemaHash, customMultiSelectNameIdMap) {
    let eventData = {};
      newValue = newValue || '';
		  oldValue = oldValue || '';
      if (property.startsWith(CUSTOM_FIELDS_PREFIX)) {
        let field = formSchemaHash[property];
        if (field) {
          if (field.inputType === 'date-time-split-field') {
            newValue = this.moment.moment(newValue).format();
            if (oldValue) oldValue = this.moment.moment(oldValue).format();
          } else if (field.inputType === 'date-field') {
            newValue = this.moment.moment(newValue).format('YYYY-MM-DD');
            if (oldValue) oldValue = this.moment.moment(oldValue).format('YYYY-MM-DD');
          } else if (field.inputType === 'checkbox-field') {
            newValue = newValue == '' ? false : newValue;
            oldValue = oldValue == '' ? false : oldValue;
          } else if (field.inputType === 'multi-select-dropdown-field') {
            newValue = this.initializeArrayForMultiSelectField(newValue);
            oldValue = this.initializeArrayForMultiSelectField(oldValue);
            newValue = newValue.map(v => customMultiSelectNameIdMap?.[property]?.[v]).toString();
            oldValue = oldValue.map(v => customMultiSelectNameIdMap?.[property]?.[v]).toString();
          } else if (field.inputType === 'auto-complete') { // for custom lookup fields we only need id instead of entire hash.
            newValue = this.extractIdForLookupFields(newValue);
            oldValue = this.extractIdForLookupFields(oldValue);
          }
          eventData[field.label] = this.marketplaceData(oldValue, newValue);
        }
      } else {
				// Default fields
				let field = formSchemaHash?.[underscore(property)];
				if (field?.inputType === 'date-time-split-field') {
					if(newValue) newValue = this.moment.moment(newValue).format();
					if (oldValue) oldValue = this.moment.moment(oldValue).format();
				} else if (field?.switchToAutocomplete) {
					newValue = this.extractIdForLookupFields(newValue);
					oldValue = this.extractIdForLookupFields(oldValue);
				}
        eventData = this.marketplaceData(oldValue, newValue);
      }
      return eventData;
  }

  extractIdForLookupFields(value) {
    if(!value) return '';
    if (Array.isArray(value)) {
      value = value.map(i => i?.id); //  if lookup field is multi select it comes as array of hash, each hash contains id
    } else { // if lookup field is single select it comes as a hash which contains id
      value = value?.id;
    }
    return value;
  }

  /*
   * -> this method prepares a map of custom multiselect fields id and value for all the multiselect fields available in the form
   * so that we dont have to looping everytime there is a change in the multiselect field in property form.
   * -> we can have multi-select custom fields inside power-select fields as well. we need to capture those nested multi-select fields name and id mapping as well
   * for that we have else condition where, if it is a power-select we check if it contains any multi-select in it, if yes, we capture the name id mapping
  */
  prepareCustomMultiselectMap(fields){
    let customMultiSelectNameIdMap = {};
    fields.forEach(field => {
      if(field.inputType === 'multi-select-dropdown-field'){
        this.formCustomMultiSelectNameIdMap(customMultiSelectNameIdMap, field);
      } else if ( field.inputType === 'power-select-dependent-field'){
        field.fields?.forEach(psField =>{
          if(psField.inputType === 'multi-select-dropdown-field'){
            this.formCustomMultiSelectNameIdMap(customMultiSelectNameIdMap, psField);
          }
        });
      }
    });
    return customMultiSelectNameIdMap;
	}

  formCustomMultiSelectNameIdMap(customMultiSelectNameIdMap, field){
    let nameIdMap = {};
    field.getChoices.forEach(choice => nameIdMap[choice.value]=choice.id);
    customMultiSelectNameIdMap[field.name] = nameIdMap;
  }

  // this method prepares map of all departments id and name, so that we don't have to do looping all the time to get the name and id of a department on field change
  prepareDepartmentMap(department){
    let departmentIdNameMap = {};
    department?.choices.forEach(choice => departmentIdNameMap[choice.id]=choice.value);
    return departmentIdNameMap;
  }

  // initial value for multi select dropdown would be undefined in new ticket
  initializeArrayForMultiSelectField(value) {
    return isArray(value) ? value : [];
  }

  getTimerEventData(timeEntryModel, timeEntryUnderscoredObj, ticketId, agentData, module) {
    let eventData = {};
		eventData['id'] = parseInt(timeEntryModel.id);
		eventData[`${module}_id`] = parseInt(ticketId);

		let timeEntryAgent = timeEntryModel.agent || agentData;
		eventData['agent_email'] = timeEntryAgent ? timeEntryAgent.email : null;
		eventData['agent_name'] = timeEntryAgent ? timeEntryAgent.name : null;

		let keyMap = MarketplaceDataConst.keyMapping['timerEventData'];
		Object.entries(keyMap).forEach(([key, value]) => {
			if (key === "timer_running" || key === "billable") {
				eventData[key] = timeEntryUnderscoredObj[value] || false;
			} else if (key === "timespent") {
        eventData[key] = TimeUtil.getDecimalTimeFromTimeString(timeEntryUnderscoredObj[value]);
			} else {
				eventData[key] = timeEntryUnderscoredObj[value];
			}
		});
		return {'time_entry': eventData};
  }

}
