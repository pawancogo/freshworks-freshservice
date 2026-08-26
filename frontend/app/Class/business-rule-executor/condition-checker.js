import { camelize } from '@ember/string';
import { get } from '@ember/object';
import { isPresent } from '@ember/utils';
import { conditionalLogger, snakeCaseToCamelCase, isObjectEmpty, unescapeHtml } from 'freshservice/utils/common';
import { dateFieldTypes, namingMap, relationShipMap, CURRENT_USER_EVALUATE_ON, ALL_DATE_FIELDS_SCHEMA_TYPES } from 'freshservice/constants/business-rule-executor';
import { conditionsHash, convertLookupFieldValues, conditionPlaceholderValue } from 'freshservice/utils/business-rule-executor';
import { INPUT_TYPE_MAP } from 'freshservice/constants/common/custom-field-map';

class ConditionChecker {
    field = {};
    condition = {};

    /**
     * Creates an instance of BR Condition Checker.
     *
     * @param {object} brCondition - { name, operator, value, evaluate_on }
     * @param {object} formFields
     * @param {object} modelSchema
     * @param {object} services
     * @param {string} prefix - contains field prefix (ex: cf_)
     */
    constructor(brCondition, formFields, modelSchema, services, prefix) {
        this.services = services;
        this.prefix = prefix;

        this._setFieldMeta(brCondition, formFields, modelSchema, services, prefix);
        this._setConditionMeta(brCondition, modelSchema, prefix);
    }

    _getDynamicNFSField(name) {
        const dynamicNFSFields = this.services?.moduleService?.dynamicNFSFields?.fields;
        // Ex: 'customFields.cfp_global_custom_planning_field_1' -> 'cf_cfp_global_custom_planning_field_1'

        return dynamicNFSFields?.[name] || dynamicNFSFields?.[name.replace(this.prefix, 'cf_')];
    }

    /**
     * Field info setter
     *
     * field -  { type, value, valueString, valueStringTrimmed, valueNumber }
     */
    _setFieldMeta(condition, fields, model, services, prefix) {
        switch (condition.evaluate_on) {
            case "current_user":
                this.field['value'] = services.currentUserData[condition.name] || '';
                this.field['type'] = condition.field_type || '';
                break;
            case "requester":{
                const currentTicketData = services.currentTicket['email'];
                const requesterData = !isObjectEmpty(currentTicketData) ? currentTicketData : services.currentUserData;
                this.field['value'] = requesterData[condition.name] || requesterData[snakeCaseToCamelCase(condition.name)] || '';
                this.field['type'] = condition.field_type || '';
                break;
            }
            case "requested_for":{
                const reqForData = services.currentTicket['requestedFor'];
                this.field['value'] = reqForData[condition.name] || reqForData[snakeCaseToCamelCase(condition.name)] || '';
                this.field['type'] = condition.field_type || '';
                break;
            }
            case "ticket":
            case "ticket_task":
            case "current_entity":
            case "change":
            case "change_task":
            case "problem":
            case "problem_task":
            case "service_request":
            {
                    const isDynNFSField = isPresent(this._getDynamicNFSField(condition.name));

                    if(condition.evaluate_on === 'service_request' && condition.name === 'quantity'){
                        this.field['type'] = '';
                        this.field['value'] = model && parseInt(get(model, condition.name));
                    }
                    else if (isDynNFSField) {
                        this.field['type'] = '';
                        this.field['value'] = this.services.moduleService?.dynamicNFSFields?.getDynamicNFSFieldValue(model, condition.name);
                    }
                    else {
                        // TODO: For SR, 'cf_' is stored in the DB itself, need to remove from the API itslef.
                        // for tickets, formSchema field name is like "customFields.color", for SR, it is just "color"
                        condition.name = namingMap[condition.evaluate_on]?.formSchemaFields[condition.name] ||
                            namingMap.formSchemaFields[condition.name] ||
                            condition.name;

                        let flatFields = fields && [...fields];

                        fields?.forEach(field => field.fields?.forEach(childField => flatFields.push(childField)));

                        const formField = flatFields?.find(field => field.name === condition.name ||
                            (condition.name.includes(`${prefix}cf_`) && `${prefix}cf_${field.name}` === condition.name) ||
                            (condition.name.includes(prefix) && `${prefix}${field.name}` === condition.name)); // ex: customField.cf_color

                        this.field['type'] = formField?.inputType || '';
                        this.field['schemaFieldType'] = formField?.type || '';

                        if(condition.evaluate_on === 'current_entity'){
                            let currLiveModel = model;
                            model = services.currentEntity;

                            // Get the updated data from the relationship
                            if (relationShipMap[condition.name]) {
                                model[condition.name] = relationShipMap[condition.name](currLiveModel);
                            }
                        }

                        this.field['value'] = model && (
                            model[camelize(condition.name)]
                            || get(model, condition.name)
                            || (formField && get(model, formField.name))
                            || (get(model, condition.name.replace('cf_', '')))
                        ) || '';

                        /*
                            Handle attachment fields specifically
                            Attachment fields use hasMany relationship which returns PromiseManyArray
                        */
                        const isAttachmentField = formField && formField.type === INPUT_TYPE_MAP.file;
                        if (isAttachmentField) {
                            // Convert Ember PromiseManyArray to plain array, default to empty array
                            this.field['value'] = this.field['value']?.toArray?.();
                        } else {
                            // lookup field - values conversion
                            this.field['value'] = convertLookupFieldValues(this.field['value']);
                        }
                    }
                }
                break;
            case "system":
                {
                    const portal = services.currentAccount.accountData.portal;
                    this.field['value'] = portal[namingMap.evaluateOnSystem[condition.name] || condition.name];
                }
                break;
            case "workspace":
                {
                    const workspaceData = Object.assign({},
                        services.workspaceData?.metadata?.custom_fields ?? {},
                        {
                            email_domain:
                                services.workspaceData?.metadata?.email_domains ?? [],
                        }
                    );
                    // In case of workspace field, for custom fields we need to check for name with 'cf_' prefix
                    this.field['value'] =
                        get(workspaceData, condition.name) ||
                        get(workspaceData, condition.name.replace('cf_', '')) ||
                        '';
                    this.field['type'] = condition.field_type || '';
                }
                break;
        }

        this.field['valueString'] = String(unescapeHtml(this.field.value)).toLowerCase();
        this.field['valueStringTrimmed'] = this.field.valueString.trim();
        this.field['valueNumber'] = this.field.value === '' ? NaN : Number(this.field.value);
    }

    /**
     * Condition info setter
     *
     * condition -  { operator, value, valueString, valueNumber }
     */
    _setConditionMeta(condition, model, prefix) {
        this.condition['operator'] = condition.operator;
        this.condition['value'] = condition.placeholder ? conditionPlaceholderValue(condition, model, prefix) : (condition.value || '');
        this.condition['valueString'] = String(unescapeHtml(this.condition.value)).toLowerCase();
        this.condition['valueNumber'] = Number(this.condition.value);
    }

    /**
     * Verify condition satisfaction
     *
     * conditionsHash - map of operator and its condition satisfaction logic
     * @return {boolean} satisfied or not.
     */
    get satisfiesCondition() {
        let satisfied;
        try {
            // we have added this.condition.operator explicitly for the case logged in user custom date field matches some value
            if(dateFieldTypes.includes(this.field.type) || this.condition.operator === 'is_in_the_range' || (this.field.type === 'formula-field' && ALL_DATE_FIELDS_SCHEMA_TYPES.includes(this.field.schemaFieldType))){
                satisfied = conditionsHash['date_operators'](this.field, this.condition, this.services);
            } else {
                satisfied = conditionsHash[this.condition.operator](this.field, this.condition);
            }
        } catch (e) {
            conditionalLogger.log('exceptions while condition evaluation', e, this.condition);
        }

        conditionalLogger.log('Comparing values :', {
            "Lhs": this.condition.value,
            "Rhs": this.field.value,
            "Operator": this.condition.operator
        }, " Result : ", satisfied);

        return satisfied;
    }
}

/**
 * conditionEvaluationState to check the sensitiveBrConditionsState & early return
 *
 * @param {object} evaluationState - existing evaluation state
 * @param {object} brCondition
 * @param {object} ruleId
 * @param {object} conditionIndex
 * @return {boolean} brCondition satisfied or not from conditionEvaluationState if available
 */
const conditionEvaluationState = (evaluationState, brCondition, ruleId, conditionIndex) => {
    if (evaluationState[brCondition.evaluate_on]) {
        const metaPointer = evaluationState[brCondition.evaluate_on].current;
        const meta = evaluationState[brCondition.evaluate_on][metaPointer];
        if (meta && meta[ruleId] && meta[ruleId][conditionIndex] !== null) {
            logSensitiveComparison(brCondition, meta[ruleId][conditionIndex]);
            return meta[ruleId][conditionIndex];
        }
    } else if((brCondition.evaluate_on === CURRENT_USER_EVALUATE_ON) && (brCondition.satisfied !== undefined)) {
        // If a logged-in user condition involves sensitive fields, it will be evaluated in the backend, and the result will be sent in the 'satisfied' attribute.
        logSensitiveComparison(brCondition, brCondition.satisfied);
        return brCondition.satisfied;
    }
};

const logSensitiveComparison = (brCondition, result) => {
    conditionalLogger.log('Comparing values:',
        {
          "Lhs": brCondition.value,
          "Rhs": 'sensitive info - unable to display',
          "Operator": brCondition.operator
        },
        "Result:", result
    );
};

/**
 * isSatisfied end-point from conditionChecker instance
 * @return {boolean} brCondition satisfied or not from satisfiesCondition.
 */
/*options = { formFields, modelSchema, services, prefix, sensitiveBrConditionsState } */
const isSatisfied = (brCondition, conditionIndex, ruleId, options) => {
    const { formFields, modelSchema, services, prefix, sensitiveBrConditionsState } = options;
    const _conditionEvaluationState = conditionEvaluationState(sensitiveBrConditionsState, brCondition, ruleId, conditionIndex);
    if (_conditionEvaluationState !== undefined) {
        return _conditionEvaluationState;
    }

    const conditionChecker = new ConditionChecker(brCondition, formFields, modelSchema, services, prefix);
    return conditionChecker.satisfiesCondition;
}

export {
    isSatisfied
}
