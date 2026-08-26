import { isEmpty, isPresent } from "@ember/utils";
import { isArray } from '@ember/array';
import { jsonStringify, serializeFields } from 'freshservice/utils/common';
import { isLocationsLookupField, modifyIncomingValueForChangeLocationsLookupField } from 'freshservice/utils/locations-lookup-utils';
import { ADV_FILTER_DEFAULT_DATE_FIELDS } from 'freshservice/constants/advanced-view-query-form';
import { IS_PROVIDED_FIELDS } from 'freshservice/constants/module-view';
import { CUSTOM_DATE_OPERATORS } from 'freshservice/constants/filter-fields-options';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default {
  // Certain choices are modified on form callbacks, same process needs to happen when BR rules are applied dynamically
  modifyChoicesForField: (choices = [], fieldName, intlService) => {
      if(fieldName === 'ticket_type') {
          const TYPE = { INC: 'Incident', ALERT: 'Alert', SR: 'Service Request', MI: 'Major Incident' };
          choices.forEach(choice => {
              if(choice.value === TYPE.INC) {
                  choice.label = intlService.moduleName('incident', { capital: true });
              } else if(choice.value === TYPE.SR) {
                  choice.label = intlService.moduleName('service_request', { capital: true });
              }   else if(choice.value === TYPE.MI) {
                  choice.label = intlService.moduleName('major_incident', { capital: true });
              } else if(choice.value === TYPE.ALERT) {
                  choice.label = intlService.t('fs.modules.alert');
              } else {
                  choice.label = choice.value;
              }
          });
      }
  },

  modifyEmailSearchQuery: (config, url, term) => {
    let extractedValue = term.match('<(.*)>');
    term =  isEmpty(extractedValue) ? term : extractedValue[1];
    return { url, term }
  },

  modifySearchQuery: (config, url, term, model) => {
    //lookup query hash updated based on the condition defined in the custom objects
    let customFields = model.customFields || {};
    let fieldsInCondition = '';
    let defaultFieldsId = {
      responder_id: 'responderId',
      group_id: 'groupId',
      department_id: 'departmentId'
    }

    //fieldsToAddQueryParams -- contains the default and custom fields defined in the condition
    if(config.fieldsToAddQueryParams.length) {
      fieldsInCondition = config.fieldsToAddQueryParams.reduce((finalFieldsObj, field) => {
        let fieldNameWithoutAccId = field.split(`_${config.currAccId}`)[0];
        let isFieldDefault = defaultFieldsId[fieldNameWithoutAccId];

        if(model[fieldNameWithoutAccId]) {
          finalFieldsObj[field] = model[fieldNameWithoutAccId];
        } else if(isFieldDefault && model[isFieldDefault]){
          finalFieldsObj[field] = model[isFieldDefault];
        } else if(fieldNameWithoutAccId in customFields && customFields[fieldNameWithoutAccId]) {
          finalFieldsObj[field] = customFields[fieldNameWithoutAccId];
        } else if(fieldNameWithoutAccId === 'email') {
          let requesterEmail = model.requesterId?.details || model.requester?.email;
          if(requesterEmail) {
            finalFieldsObj[field] = requesterEmail;
          }
        } else if(fieldNameWithoutAccId === 'owner_id') {
          let ownerValue = model.responderId;
          if(ownerValue){
            finalFieldsObj[field] = ownerValue;
          }
        }
        return finalFieldsObj;
      }, {});
      fieldsInCondition = serializeFields(fieldsInCondition);
    }
    url += fieldsInCondition;

		if (config.workspaceId) {
			url += `&workspace_id=${config.workspaceId}`;
		}

    return {
      url, term
    }
  },

  // add's a prefix to all custom fields (model)
  handlePrefixPreProcessing: (fields, add = true, prefix = 'cf_') => {
    if (Array.isArray(fields)) {
      fields.forEach(field => {
        if(!field.default_field) {
          field.name = add ? `${prefix}${field.name}` : field.name.slice(3);
          if(field.nested_fields.length) {
            field.nested_fields.forEach(nestedField => {
              nestedField.name = add ? `${prefix}${nestedField.name}` : nestedField.name.slice(3);
            });
          }
        }
      });
    }
  },

  handlePrefixPostProcessing: (fields, add = true, prefix = 'cf_') => {
    // cloning is required because final json is passed by reference, and cf_ is removed from the reference itself,
    // if there an error in processing the json and we post process this again it will remove further 3 more characters
    // so its better to clone and work on clone.
    let clonedFields = [];

    fields.forEach(field => {
      let cloned = { ...field };
      if(cloned.type === 'custom_field') {
        cloned.condition = add ? `${prefix}${cloned.condition}` : cloned.condition.slice(3);
        cloned.nested_fields?.forEach(nestedField => {
          nestedField.condition = add ? `${prefix}${nestedField.condition}` : nestedField.condition.slice(3);
        });
      }
      clonedFields.push(cloned);
    });

    return clonedFields;
  },

  processQueryHashForAPI(queryParams, momentService, customDateFields = [], skipRemoveCFInCustomfields, module, returnAsJSON = false) {
    // if null
    if(!queryParams) return queryParams;

    // if not null, it will be either a string from count call or a hash from index api call
    let queryHash = JSON.parse(queryParams || null);
    let dateFields = ['created_at', 'planned_start_date', 'planned_end_date', ...customDateFields];

		// for task list page, due_date should be a single select
		if(module === 'task') {
			dateFields.push('due_date');
		}

    if(queryHash) {
      // handle 'any' for API
      if(queryHash.length === 1 && dateFields.includes(queryHash[0].condition) && queryHash[0].value === '-1') {
        queryHash = '[]';
      } else {
        queryHash = queryHash.filter(field => {

          if(dateFields.includes(field.condition) && isPresent(field.value?.from) && isPresent(field.value?.to)) {
            // format UTC to API format
            field.value.from = momentService.moment(field.value.from).locale('en').format();
            field.value.to = momentService.moment(field.value.to).locale('en').format();

            const JOURNEY_MODULES = ['journey-request', 'journey-request-activity'];

            if (JOURNEY_MODULES.includes(module)) {
              // Updating 'to' value to the last second of the selected day by adding 1 day and subtracting 1 second (11:59:59 PM)
              field.value.to = momentService.moment(field.value.to).add(1, 'd').subtract(1, 's').locale('en').format();
              // Journey modules expect 'in_between' operator for custom range and 'with_in' for other date options.
              field.operator = CUSTOM_DATE_OPERATORS.between;
            }
          }
          if (IS_PROVIDED_FIELDS[module]?.includes(field.condition) && isPresent(field.value)) {
            field.operator = field.value;
          }

          // ignore 'any'

          if(!dateFields.includes(field.condition) || (dateFields.includes(field.condition) && field.value !== '-1')) return field;
        });

        if(!skipRemoveCFInCustomfields) {
          queryHash = queryHash.filter(field => {
            if (field.type === 'custom_field') {
              // remove cf_ before sending to api, but maintain in ui
              // even if there was another custom field with name cf_ the preprocessor would add another cf_ and remove only that
              field.condition = field.condition.slice(3);
            }
            return field;
          });
        }
        queryHash = jsonStringify(queryHash);
      }
    }

    if (returnAsJSON) {
      return JSON.parse(queryHash);
    }
    return queryHash;
  },

  processAdvancedQueryHashForAPI(advancedQueryHash, momentService, customDateFields = [], skipRemoveCFInCustomFields = false, module) {
    // if null
    if(!advancedQueryHash) return advancedQueryHash;

    // if not null, it will be either a string from a hash from index api call
    let advancedQueryJSON = JSON.parse(advancedQueryHash || null);
    let dateFields = ['planned_start_date', 'planned_end_date', ...ADV_FILTER_DEFAULT_DATE_FIELDS, ...customDateFields];

    if(advancedQueryJSON) {
      ['all', 'any'].forEach(key => {
        if (advancedQueryJSON[key]) {
          const queryHash = advancedQueryJSON[key];
          const updatedQueryHash = [];

          queryHash.forEach(field => {
            const isDateField = dateFields.includes(field.condition);
            const isDateRangePresent = isPresent(field.value?.from) && isPresent(field.value?.to);

            if (isDateField && isDateRangePresent) {
              field.value.from = momentService.moment(field.value.from).locale('en').format();
              field.value.to = momentService.moment(field.value.to).locale('en').format();
            }

            if (field.type === 'custom_field' && !skipRemoveCFInCustomFields) {
              // remove cf_ before sending to api, but maintain in ui
              // even if there was another custom field with name cf_ the preprocessor would add another cf_ and remove only that
              field.condition = field.condition.slice(3);
              field.nested_fields?.forEach(nestedField => {
                nestedField.condition = nestedField.condition.slice(3);
              });
            }

            if (IS_PROVIDED_FIELDS[module]?.includes(field.condition) && isPresent(field.value)) {
              field.operator = field.value;
            }

            updatedQueryHash.push(field);
          });

          // Replace the original array with the updated one
          advancedQueryJSON[key] = updatedQueryHash;
        }
      });
    }
    advancedQueryJSON = jsonStringify(advancedQueryJSON);

    return advancedQueryJSON;
  },

  // update lookup field conditions - values to have meta data
  processTPCRFilterPayload(payload, customLookupUnassigned, hasAdvancedQueryHash, currentUser, intl, moment, module, currentAccount) {
    const payloadMeta = payload.meta;
    const lookupSourceData = {};

    if (payloadMeta) {
      // create lookupSourceData map
      const lookupMeta = Object.values(payload.meta).filter(meta => meta[0]?.datasource);
      lookupMeta.forEach(meta => {
        const datasource = meta[0].datasource;
        if (!lookupSourceData[datasource]) {
          lookupSourceData[datasource] = {};
        }
        meta.forEach(source => {
          lookupSourceData[datasource][source.id] = source;
        });
      });
    }

    if(hasAdvancedQueryHash) {
      Object.keys(payload.advanced_query_hash).forEach(key => {
        this.modifyTPCRFilterQueryHash(payload.advanced_query_hash[key], payloadMeta, customLookupUnassigned, lookupSourceData, currentUser, intl, moment, module, currentAccount);
      });
    } else {
      this.modifyTPCRFilterQueryHash(payload.query_hash, payloadMeta, customLookupUnassigned, lookupSourceData, currentUser, intl, moment, module, currentAccount);
    }

  },

  modifyTPCRFilterQueryHash(queryHash, payloadMeta, customLookupUnassigned, lookupSourceData, currentUser, intl, moment, module, currentAccount) {
    const unassignedId = String(customLookupUnassigned.id);

    queryHash.forEach((query) => {
      // update custom_lookup field query value
      if(payloadMeta) {
        if (query.datasource) {
          if (lookupSourceData[query.datasource] || (isArray(query.value) && query.value.includes(unassignedId))) {
						query.value = query.value.reduce((acc, choice) => {
              if (choice === unassignedId) {
                acc.push(customLookupUnassigned);
                return acc;
              }
              const sourceData = lookupSourceData[query.datasource][choice];
              if (sourceData) {
                const result = { id: +choice, value: sourceData.value };
                if (sourceData.workspace) {
                  result.workspace = {
                    id: sourceData.workspace.id,
                    name: sourceData.workspace.name
                  }
                }
                acc.push(result);
              }
              return acc;
            }, []);
          } else {
            query.value = [];
          }
        }

        // populate data from meta into queryHash
        if(query.condition in payloadMeta) {
          if (isArray(query.value) && query.value.includes(unassignedId)) {
            //	"-1" (empty/unassigned option) will not be present in meta.
            let unassignedIndex = query.value.indexOf(unassignedId);
            payloadMeta[query.condition].splice(unassignedIndex, 0, customLookupUnassigned);
          }

          if(currentAccount && isArray(payloadMeta[query.condition])) {
            payloadMeta[query.condition].forEach(choice => {
							if(choice.workspace && (+choice.workspace.id === GLOBAL_WORKSPACE_DISPLAY_ID
									|| (!currentAccount.hasTempFeature('msp_ws_multi_select') && window.WorkspaceStrategiesUtils?.canRemoveWorkspace?.({ strategy: currentAccount.mode, field: query.condition })))) {
									delete choice.workspace;
							}
            });
          }

          query.value = payloadMeta[query.condition];

          if(query.condition === 'requester_id' && query.value.length) {
            query.value.map(choice => {
              if(choice.id === +currentUser.userId) {
                choice.name = `${choice.name} (${intl.t('fs.common.me')})`;
              }

              if(choice.deleted) {
                choice.name = `${choice.name} (${intl.t('fs.common.deactivated')})`;
              }
            });
          }
        }
      }

      // convert API format to UTC
      if((query.condition === 'created_at' || query.condition === 'planned_start_date' || query.condition === 'planned_end_date') && query.value?.from && query.value?.to) {
        query.value.from = moment.moment(query.value.from).locale('en').toISOString();
        query.value.to = moment.moment(query.value.to).locale('en').toISOString();
      }

      if(query.type === 'custom_field') {
        query.condition = `cf_${query.condition}`;
        query.nested_fields?.forEach(nestedQuery => {
          nestedQuery.condition = `cf_${nestedQuery.condition}`;
        });
      }

      if(module === 'ticket') {
        if(query.condition === 'ticket_type' && query.operator == 'is') {
          query.operator = 'is_in';
          query.value = [query.value];
        }

        // hack for default fixture filter
        if(query.condition === 'due_by' || query.condition === 'fr_due_by' && isArray(query.value)) {
          query.value = query.value.map(val => val.toString());
        }
      }

      if(IS_PROVIDED_FIELDS[module]?.includes(query.condition) && isPresent(query.value)) {
        query.operator = 'is'
      }

      // payload changes for `change` lookup location field
      if(module === 'change' && isLocationsLookupField(query)) {
        query.value = modifyIncomingValueForChangeLocationsLookupField(query.value);
      }
    });
  },

	addPlaceholderOptionForDropdownField(formSchemaField, formFieldModel) {
		if (!formSchemaField || !formFieldModel) return;

		let isDropdownField = formSchemaField.inputType === 'power-select-field';
		let isNestedField = formSchemaField.isNestedField;

		if (isDropdownField || isNestedField) {
			let setPlaceholder = (formSchemaField, formFieldModel, isNestedField) => {
				if (!formSchemaField || !formFieldModel) return;

				let placeholder = formFieldModel.placeholder;

				if (placeholder) {
					formSchemaField.allowNull = true;
					formSchemaField.allowNullLabel = placeholder;

					let fieldClasses = formSchemaField.fieldClasses ? formSchemaField.fieldClasses.split(',') : [];
					fieldClasses.push('ember-power-select-with-placeholder');
					formSchemaField.fieldClasses = fieldClasses.join(' ');

					if (isNestedField) {
						formFieldModel.nestedFields?.forEach((nestedFieldOfTypeFormField, index) => {
							let isLevel1 = index === 0;
							let formSchemaFieldForNestedField = isLevel1 ? formSchemaField.fields[0] : formSchemaField.fields[0]?.fields[0];
							setPlaceholder(formSchemaFieldForNestedField, nestedFieldOfTypeFormField);
						});
					}
				}
			}

			setPlaceholder(formSchemaField, formFieldModel, isNestedField);
		}
	}
}
