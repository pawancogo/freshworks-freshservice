import moment from 'moment';
import TimeUtil from 'freshservice/utils/time-util';
import { isArray } from '@ember/array';
import { camelize } from '@ember/string';
import { customFieldModuleFieldsNameMap, customFieldNamePrefix, namingMap, BR_TASK_MODULES } from 'freshservice/constants/business-rule-executor';
import { ARRAY_UTILS } from 'freshservice/utils/common';
import { get } from '@ember/object';

/**
 * collect DisplayIDs from BR action values based on populate/remove
 * @return {array} DisplayIDs
 */
const _collectDisplayIDs = (choices, displayIds, doesNotContain) => {
    if (typeof choices[0] !== 'object') return choices;
    choices.forEach(i => {
        displayIds.push(i.display_id);
        if (i.nested_options || [].length) {
            if (doesNotContain) displayIds.pop();
            _collectDisplayIDs(i.nested_options, displayIds, doesNotContain);
        }
    });
    return displayIds;
};

/**
 * recursive set nested choices utilitybased on populate/remove (In-place)
 */
const _filterChoices = (choices, contain, displayIds) => {
    choices.reduceRight(function(acc, choice, index, object) {
        const hasChoice = displayIds.has(choice.display_id) || displayIds.has(+choice.display_id);
        if (hasChoice === contain) {
            object.splice(index, 1);
        } else if (choice.nested_options || [].length) {
            _filterChoices(choice.nested_options, contain, displayIds);
        }
    }, []);
};

/**
 * set choices based on populate/remove
 */
const setChoices = (choices, constraint, contain, customMatch) => {
    const matchingProperty = customMatch || choices[0]?.display_id && 'display_id' || 'id';
    choices.reduceRight(function(acc, choice, index, object) {
        const hasChoice = constraint.has(choice[matchingProperty]) || constraint.has(+choice[matchingProperty]);
        if (hasChoice === contain) {
            object.splice(index, 1);
        }
    }, []);
};

/**
 * set nested choices based on populate/remove
 */
 const setNestedChoices = (field, constraints, action) => {
    _filterChoices(field.choices, action === 'remove', constraints);
};

/**
    set Formsev nested chocies
*/
const setFormservNestedChoices = (fieldSrcCopy, itemList, contain) => {
    let fields = fieldSrcCopy.fields;

    fieldSrcCopy.choices = _filterFormservNestedchoices(fieldSrcCopy.choices, itemList, contain, fieldSrcCopy.id); // level_1 choices

    if(fields[0]) {
        fields[0].choices = _filterFormservNestedchoices(fields[0].choices, itemList, contain, fieldSrcCopy.id); // level_2 choices
        if(fields[0].fields[0]) {
            fields[0].fields[0].choices = _filterFormservNestedchoices(fields[0].fields[0].choices, itemList, contain, fieldSrcCopy.id); // level_3 choices
        }
    }
};

/**
    set dependent_ids array of each nested level based on BR itemList array
*/
const _filterFormservNestedchoices = (choices, itemList, contain, parentFieldId) => {
    let dependent_choices;
    let hasIdinItemList = (id) => itemList.has(id.replace(parentFieldId + '-', '')) == contain;

    return choices.filter((level_choice) => {
        if (hasIdinItemList(level_choice.id)){
            dependent_choices = (level_choice.dependent_ids.choice || []).filter(item => hasIdinItemList(item));
            level_choice.dependent_ids.choice = dependent_choices;
            return level_choice;
        }
    });
};

/**
 * conditionsHash - condition satisfaction logic (Compares field & BR condition)
 */
const conditionsHash = {
    not_selected: (field) => (field.valueNumber !== 1),
    selected: (field) => (field.valueNumber === 1),
    is: (field, condition) => {
        if (Array.isArray(field.value)) {
            // Check if any value in the field array equals the condition value
            return field.value.some(value => {
                const fieldValue = String(value?.id || value).toLowerCase();
                return fieldValue === condition.valueString;
            });
        } else {
            // Original single value logic
            return field.valueString === condition.valueString;
        }
    },
    is_not: (field, condition) => {
        if (Array.isArray(field.value)) {
            // Check if none of the values in the field array equal the condition value
            return !field.value.some(value => {
                const fieldValue = String(value?.id || value).toLowerCase();
                return fieldValue === condition.valueString;
            });
        } else {
            // Original single value logic
            return field.valueString !== condition.valueString;
        }
    },
    greater_than_or_eql: (field, condition) => (field.valueNumber >= condition.valueNumber),
    less_than_or_eql: (field, condition) => (field.valueNumber <= condition.valueNumber),
    greater_than: (field, condition) => (field.valueNumber > condition.valueNumber),
    less_than: (field, condition) => (field.valueNumber < condition.valueNumber),
    starts_with: (field, condition) => {
        if (Array.isArray(field.value)) {
            // Check if any value in the field array starts with the condition value
            return field.value.some(value => 
                String(value).toLowerCase().startsWith(condition.valueString)
            );
        } else {
            return field.valueStringTrimmed.startsWith(condition.valueString);
        }
    },
    ends_with: (field, condition) => {
        if (Array.isArray(field.value)) {
            // Check if any value in the field array ends with the condition value
            return field.value.some(value => 
                String(value).toLowerCase().endsWith(condition.valueString)
            );
        } else {
            return field.valueStringTrimmed.endsWith(condition.valueString);
        }
    },
    is_empty: (field) => {
        // Handle arrays and hasMany relationships (e.g., attachment fields)
        // Check for arrays or objects with length property (but exclude strings)
        if (Array.isArray(field.value) || (typeof field.value === 'object' && field.value?.length !== undefined)) {
            return !field.value || field.value.length === 0;
        }
        // Default string-based check for text fields
        return !field.valueStringTrimmed;
    },
    is_not_empty: (field) => {
        // Handle arrays and hasMany relationships (e.g., attachment fields)
        // Check for arrays or objects with length property (but exclude strings)
        if (Array.isArray(field.value) || (typeof field.value === 'object' && field.value?.length !== undefined)) {
            return field.value && field.value.length > 0;
        }
        // Default string-based check for text fields
        return !!field.valueStringTrimmed;
    },
    contains: (field, condition) => {
        let satisfied = false;
        if (field.value) {
            // 3 possible cases, string to array search, array to string search, array to array search
            if (Array.isArray(condition.value) && Array.isArray(field.value)) {
                for (let i = 0; i < condition.value.length; i++) {
                    if (field.value.find(value => (value?.id || value) == condition.value[i])) {
                        satisfied = true;
                        break;
                    }
                }
            } else if (typeof condition.value === 'string' &&
                (Array.isArray(field.value) ? field.value.find(value => value == condition.value) : field.value.includes(condition.value))) {
                satisfied = true;
            } else if (Array.isArray(condition.value) && condition.value.find(value => value == field.value)) {
                satisfied = true;
            }
        }
        return satisfied;
    },
    does_not_contain: (field, condition) => {
        let satisfied = false;
        if (Array.isArray(condition.value) && Array.isArray(field.value)) {
            satisfied = true;
            for (let i = 0; i < condition.value.length; i++) {
                if (field.value.find(value => (value?.id || value) == condition.value[i])) {
                    satisfied = false;
                    break;
                }
            }
        } else if (typeof condition.value === 'string' &&
            (Array.isArray(field.value) ? !field.value.find(value => value == condition.value) : !field.value.includes(condition.value))) {
            satisfied = true;
        } else if (Array.isArray(condition.value) && !condition.value.find(value => value == field.value)) {
            satisfied = true;
        }
        return satisfied;
    },
    date_operators: (field, condition, { currentUser }) => {
        if (field.value && moment(field.value).isValid()) {
            // as all date/date time picker values come in UTC, so convert it to local value of the user set timezone
            const dateValue = (typeof field.value === 'string') ? currentUser.moment.moment(field.value).format().split('T')[0] : field.value;
            const selectedDate = moment(dateValue);

            if (condition.operator === "is_in_the_range") {
                if (Array.isArray(condition.value)) {
                    const startDate = moment(condition.value[0]),
                            endDate = moment(condition.value[1]);

                    if (selectedDate.isSame(startDate) || selectedDate.isAfter(startDate) &&
                        selectedDate.isBefore(endDate) || selectedDate.isSame(endDate)) {
                        return true;
                    }
                }
            }
            else{
                const conditionDate = moment(condition.value),
                    conditionNumber = condition.valueNumber;

                switch (condition.operator) {
                    case "is":                  return selectedDate.isSame(conditionDate);
                    case "is_not":              return !selectedDate.isSame(conditionDate);
                    case "is_not_empty":        return !!field.valueString;
                    case "greater_than":        return selectedDate.isAfter(conditionDate);
                    case "greater_than_or_eql": return selectedDate.isSame(conditionDate) || selectedDate.isAfter(conditionDate);
                    case "less_than":           return selectedDate.isBefore(conditionDate);
                    case "less_than_or_eql":    return selectedDate.isSame(conditionDate) || selectedDate.isBefore(conditionDate);
                    case "exactly_ago":         return TimeUtil.checkExactlyAgo(selectedDate, conditionNumber);
                    case "not_exactly_ago":     return !TimeUtil.checkExactlyAgo(selectedDate, conditionNumber);
                    case "exactly_away":        return TimeUtil.checkExactlyAway(selectedDate, conditionNumber);
                    case "not_exactly_away":    return !TimeUtil.checkExactlyAway(selectedDate, conditionNumber);
                    case "atleast_ago":         return TimeUtil.checkAtleastAgo(selectedDate, conditionNumber);
                    case "not_atleast_ago":     return !TimeUtil.checkAtleastAgo(selectedDate, conditionNumber);
                    case "atleast_away":        return TimeUtil.checkAtleastAway(selectedDate, conditionNumber);
                    case "not_atleast_away":    return !TimeUtil.checkAtleastAway(selectedDate, conditionNumber);
                }
            }
        }
        else if(condition.operator === "is_empty") {
            return !field.valueString;
        }
        return false;
    }
};
conditionsHash['includes'] = conditionsHash.contains;
conditionsHash['does_not_include'] = conditionsHash.does_not_contain;


/**
 * optimze populate/remove actions
 *
 * 1) delete 'remove' from 'remove > populate' action pattern
 * 2) replace action.values by display ID's for nested fields processed by remove/populate specific ID collector
 */
const optimizePopulateRemoveActions = (rule) => {
    const invalidActionTrace = {};
    let action;
    for (let index = rule.action_data.action.length - 1; index >= 0; index--) {
        action = rule.action_data.action[index];
        if (['populate', 'remove'].includes(action.property)) {
            if (action.property === 'remove') {
                if (invalidActionTrace[action.name[0]]) {
                    rule.action_data.action.splice(index, 1);
                    continue;
                }
            } else {
                invalidActionTrace[action.name[0]] = 'populate';
            }
            if (action.values && action.values[0] && Object.prototype.hasOwnProperty.call(action.values[0], 'nested_options')) {
                action.values = _collectDisplayIDs(action.values, [], action.property === 'remove');
                delete action.nested_levels;
            }
        }
    }
};

/**
 * process custom fields naming prefix
 *
 * @param {object} rule - business rule
 * @param {object} prefix - {formSchema prefix,  fieldName prefix} from page level configuration; eg. {'customFields.', 'cf_'}
 * @param {string} regex - formSchema prefix regex
 * create customFieldModuleFieldsNameMap; if formschema field prefix !== fieldName prefix (to use to fetch field from moduleFields)
 */
const processCustomFieldNamePrefix = (rule, prefix, regex) => {
    rule.action_data.action.forEach(action => {
        action.name.forEach(name => {
            if (regex.test(name)) {
                customFieldModuleFieldsNameMap[name] = name.replace(regex, prefix.fieldName);
            }
        });
    });
};

/**
 * combine - field BR actions
 *
 * @param {object} actions - business rules actions
 * possible combinations of actions are (1) [{populate}, {remove}], (2) [{populate}], (3) [{remove}]
 * This util combines combination (1)
 * @return {array} combined action ([populate] - [remove] choices)
 */
const combinePopulateRemoveActions = (actions) => {
    if (actions.length) {
        let reducedActions = actions.reduce((reducingActions, action) => {
            action.values.forEach(value => {
                if(!reducingActions[action.property]) {
                    reducingActions[action.property] = new Set();
                }
                reducingActions[action.property].add(value);
            });
            return reducingActions;
        }, {});

        // Doing sort to maintain actions in the order of, populate in 0, and remove in 1 indices respectively
        const combinedActionsArr = Object.keys(reducedActions).sort().map(key => {
            return {property: key, values: reducedActions[key]};
        });

        let removeChoices = combinedActionsArr[1]?.values;
        if (removeChoices && removeChoices.size) {
            return {
                property: 'populate',
                values: new Set([...actions[0].values].filter(choice => !removeChoices.has(choice)))
            }
        }
        return combinedActionsArr[0];
    }
    return {};
};

/**
 * convert - Lookup field values.
 * Single lookup field model value format: {id: value1}
 * Multi lookup field model value format: [{id: value1}, {id: value2}]
 * The output would be, {id: value1} => "id", [{id: value1}, {id: value2}] => ["id"s]
 *
 * @param {value} model value
 * @return {value} converted value
 */
const convertLookupFieldValues = (value) => {
    if (isArray(value) && value.length && value[0]['id']) {
        value = value.map(_value => _value.id);
    } else if (value['id']) {
        value = value.id;
    }
    return value;
}

// remove custom fields prefix and suffix accountId
const customFieldsFormatter = (fields, module, accountId, fieldSchema) => {
    const customFieldPrefix = (customFieldNamePrefix[module] || {}).formSchema || '';

    let findSRNameMatch = (modelFieldName, brFieldName) => {
        return modelFieldName === brFieldName.replace('customField.', '') || modelFieldName === brFieldName.replace('customField.cf_', '')
    }

    return fields.map(fieldName => {
        if (module === 'service_request' && fieldName.includes('customField.')) {
            return fieldSchema.find((_field) => findSRNameMatch(_field.name, fieldName))?.formserv_field_name;
        } else if (fieldName.includes(customFieldPrefix)) {
            const accountIdSuffix = BR_TASK_MODULES.includes(module) ? '' : `_${accountId}`;
            return (fieldSchema.length && fieldSchema.find((_field) => _field.name === fieldName.replace(customFieldPrefix, ''))?.formserv_field_name) || `${fieldName.replace(customFieldPrefix, '')}${accountIdSuffix}`;
        } else {
            return fieldName;
        }
    });
}

/**
 * get change in field states by BR to exclude in API validation
 *
 * @param {object} initialState - Original form fields state
 * @param {object} brState - BR modified form fields state
 * @param {string} module - module name
 * @param {number} accountId - current account ID
 * @return {object} BR modified states - {hidden, validationExcludes}
 */
const brModifiedFieldStates = ({initialState, brState, module, accountId, closureRuleFieldStates = [], fieldSchema = []}) => {
    let optional = [];
    let disabled = [];
    let hidden = [];
    let _field;
    for (_field in brState) {
        const field = brState[_field];
        !field.required && optional.push(_field);
        !field.editable && disabled.push(_field);
        field.hidden && hidden.push(_field);
    }

    optional = ARRAY_UTILS.difference(optional, initialState.optional);
    disabled = ARRAY_UTILS.difference(disabled, initialState.disabled);
    hidden = ARRAY_UTILS.difference(hidden, initialState.hidden);

    // field was marked as not required via a BR rule, but required for closure it must be passed to API for skipping it
    // otherwise 400 error message would be thrown if the field is not sent in optional
    for (_field in brState) {
        !_field.required && closureRuleFieldStates.includes(_field) && !optional.includes(_field) && optional.push(_field);
    }

    return {
        hidden,
        validationExcludes: {
            optional: customFieldsFormatter(optional, module, accountId, fieldSchema),
            disabled: customFieldsFormatter(disabled, module, accountId, fieldSchema),
            hidden: customFieldsFormatter(hidden, module, accountId, fieldSchema)
        }
    };
}

const srFieldNameSanitize = (fieldStates) => {
    /* eslint-disable no-unused-vars */
    for (let itemId in fieldStates) {
        for (let state in fieldStates[itemId]) {
            if (Array.isArray(fieldStates[itemId][state])) {
                fieldStates[itemId][state] = fieldStates[itemId][state]?.map(fieldName => fieldName.replace('sr_', ''));
            }
        }
    }

    return fieldStates;
}

/**
 * exclude hidden fields from form payload
 *
 * @param {object} payload - form payload
 * @param {fields[]} hiddenFields - BR modified hidden fields
 * @param {string} module - module name
 * @return {object} payload - hidden fields excluded
 */
const excludeHiddenFields = (payload, hiddenFields, module) => {
    if (hiddenFields && hiddenFields.length) {
        const customFieldPrefix = (customFieldNamePrefix[module] || {}).formSchema || '';
        hiddenFields.forEach(field => {
            if (payload.custom_fields && field.includes(customFieldPrefix)) {
                delete payload.custom_fields[field.replace(customFieldPrefix, '')];
            } else if ((field in payload) && (payload[field] === undefined)) {
                // delete default field value if it is undefined, accepted values are null, alphanumeric chars
                delete payload[field];
            } else if (module === 'service_request') {
                let _customField;
                for (_customField in payload.custom_fields) {
                    if (`customField.cf_${_customField}` === field || `customField.${_customField}` === field) {
                        delete payload.custom_fields[_customField];
                    }
                }
            }
        });
    }

    return payload;
}

/**
 * set executionInitiators (business rules conditions-field-names)
 *
 * @param {object} rule - business rule
 * @param {string} module - module name
 * @param {string||boolean} srFormSchemaPrefix - SR 'formSchema prefix' OR false if its not SR Module
 * @param {object} executionInitiators - placeholder Set to add conditions field name
 */
const setExecutionInitiators = (rule, module, srFormSchemaPrefix, executionInitiators) => {
    if (!rule.is_validation) {
        (rule.condition_data.any || rule.condition_data.all || []).forEach(condition => {
            if ([module, 'current_entity', 'requester'].includes(condition.evaluate_on)) {
                const conditionName = namingMap[module]?.formSchemaFields[condition.name] || namingMap.formSchemaFields[condition.name] || condition.name;
                executionInitiators.add(conditionName);
                executionInitiators.add(camelize(conditionName));

                // SR module specific field name pattern
                if (module === 'service_request') {
                    const processPrefixInName = (_prefix) => {
                        conditionName.includes(_prefix) && executionInitiators.add(conditionName.replace(_prefix, ''));    
                    }
                    
                    processPrefixInName(`${srFormSchemaPrefix}cf_`);
                    processPrefixInName(srFormSchemaPrefix);
                    executionInitiators.add(conditionName.replace('cf_', ''));
                }
            }
            if (module === 'service_request') {
                if (condition.evaluate_on === 'requester') {
                    executionInitiators.add('email');
                } else if (condition.evaluate_on === 'requested_for') {
                    executionInitiators.add('requestedFor');
                }
            }
        });
    }
}

/**
 * Business rule Executor - Initial data preparation
 */
const optimizeRulesAndPrepareInitData = (rules, { module, prefix }, executionInitiators) => {
    const _processCustomFieldNamePrefix = (prefix?.fieldName && prefix.formSchema !== prefix.fieldName);
    const regex = new RegExp(`^${prefix.formSchema}`);
    const srFormSchemaPrefix = (module === 'service_request') && prefix.formSchema;
    rules.forEach(rule => {
        setExecutionInitiators(rule, module, srFormSchemaPrefix, executionInitiators);
        if (_processCustomFieldNamePrefix) {
            processCustomFieldNamePrefix(rule, prefix, regex);
        }
        optimizePopulateRemoveActions(rule);
    });
}

/**
 * reset field states - populate/remove choices
 *
 * @param {object} fieldState - BR derived form fields state
 */
const resetFieldStatesChoices = (fieldState) => {
    let fieldName;
    for(fieldName in fieldState) {
        if(fieldState[fieldName].hasReverse) {
            fieldState[fieldName].choices = [];
        }
    }
}

/**
 * set SR BR validation excludes
 *
 * @param {object} modelSchema - form payload
 * @param {number} formId - Payload key (Service Request Item ID)
 * @param {object} brFieldStates - derived br modified Field States
 * @param {array} childItems(optional) - additional child items of the service request
 */
const setSrValidationExcludes = (modelSchema, formId, brFieldStates, childItems) => {
    if (formId) {
        // non-mandated additional-bundle items
        const optionalBundleItems = brFieldStates.excludes[formId].optional.filter(field => field.includes('bundleitem_'));
        if (optionalBundleItems.length) {
            brFieldStates.excludes['bundle_items'] = {
                [formId]: optionalBundleItems.map(name => name.split('bundleitem_')[1])
            };
        }

        // additional(child) items
        (modelSchema.childItems || []).forEach(childItem => {
            if(childItem.brExecutor){//include exclusion only if child has BR set
                const serviceItemFormId = childItems.findBy('id', childItem.service_item_id).formId;
                brFieldStates.excludes[serviceItemFormId] = childItem.brExecutor.getFieldStates(
                        serviceItemFormId
                    ).excludes[serviceItemFormId];
            }
        });
    }
}

const conditionPlaceholderValue = (condition, model, prefix) => {
    if (condition.value === 'system.current_date') {
        let currentDate = new Date();
        currentDate.setHours(0, 0, 0, 0);
        return currentDate;
    } 
    return get(model, condition.value?.replace(`${prefix}cf_`, prefix)); 
}

/**
 * Apply hidden tabs based on BR state for assets and tasks
 * @param {object} model - The model object with hideAssetTabforBR and hideTaskTabforBR properties
 * @return {object} hiddenTabs - Object with assets and tasks visibility state
 */
const applyHiddenTabs = (model) => {
    const hideAssets = model?.hideAssetTabforBR;
    const hideTasks = model?.hideTaskTabforBR;
    // Note: We can add Tab names here to hide it from the Tab list
    return {
        "assets": hideAssets,
        "tasks": hideTasks
    };
};

/**
 * Reset BR properties on model cleanup
 * @param {object} model - Model object with hideAssetTabforBR and hideTaskTabforBR properties to reset
 */
const resetHiddenTabs = (model) => {
    if (model) {
        model.hideAssetTabforBR = null;
        model.hideTaskTabforBR = null;
    }
};

export {
    setChoices,
    setNestedChoices,
    combinePopulateRemoveActions,
    setFormservNestedChoices,
    convertLookupFieldValues,
    conditionsHash,
    brModifiedFieldStates,
    excludeHiddenFields,
    resetFieldStatesChoices,
    optimizeRulesAndPrepareInitData,
    setSrValidationExcludes,
    srFieldNameSanitize,
    conditionPlaceholderValue,
    applyHiddenTabs,
    resetHiddenTabs
}
