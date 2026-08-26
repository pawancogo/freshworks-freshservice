import { set } from '@ember/object';
import { isPresent } from '@ember/utils';
import { deepCloneNestedObject, conditionalLogger, isObjectEmpty } from 'freshservice/utils/common';
import { JWT } from 'freshservice/utils/jwt';
import {
    setChoices,
    brModifiedFieldStates,
    resetFieldStatesChoices,
    optimizeRulesAndPrepareInitData,
    setSrValidationExcludes,
    srFieldNameSanitize
} from 'freshservice/utils/business-rule-executor';
import { nonFormSchemaFields } from 'freshservice/constants/business-rule-executor';
import { isSatisfied } from './condition-checker';
import ActionProcessor from './action-processor';
import { decamelize } from '@ember/string';
import { A } from '@ember/array';

export default class BusinessRuleExecutor {
    nonFormSchemaFields = deepCloneNestedObject(nonFormSchemaFields);
    bundleStates = {};
    _lookupFieldActions = {};
    _originalFieldStates = { optional: [], disabled: [], hidden: []};
    _closureRuleFieldStates = [];
    _fieldStates = {};
    // rules conditions-field-names
    _executionInitiators = new Set();
    actionProcessor;
    sensitiveBrConditionsState = { requester: {}, requested_for: {} };

    /**
     * Creates an instance of BR Executor.
     *
     * @param {object} moduleConfig - { module name, prefix - customFieldNamePrefix config }
     * @param {object} brConfig - { business_rules, service Instances }
     */
    constructor(moduleConfig, brConfig) {
        this.moduleConfig = moduleConfig;
        this.rules = brConfig.business_rules;
        this.services = brConfig.services;
        this.services.currentEntity = this.services.currentEntity || {};
        optimizeRulesAndPrepareInitData(this.rules, this.moduleConfig, this._executionInitiators);
        this.bundleStates = moduleConfig.bundleStates || {};
    }

    /**
     * Process Conditions against the model data
     *
     * @param {object} condition - any/all conditions
     * @param {object} modelSchema - model data
     * @param {number} ruleId - BR ID
     * @return {boolean} satisfied or not.
     */
    _processConditions(condition, modelSchema, ruleId) {
        conditionalLogger.log('Conditions :', condition);
        let satisfied = true;
        let options = {
            formFields: this.formFields,
            modelSchema,
            services: this.services,
            prefix: this.moduleConfig.prefix.formSchema,
            sensitiveBrConditionsState: this.sensitiveBrConditionsState
        };

        if (condition.any) {
            satisfied = condition.any.some((_condition, index) => isSatisfied(_condition, index, ruleId, options));
        } else {
            satisfied = !condition.all?.some((_condition, index) => !isSatisfied(_condition, index, ruleId, options));
        }

        conditionalLogger.log(`Conditions Satisfied : ${satisfied}`);
        return satisfied;
    }

    /**
     * Validate non form schema fields (assets, attachments, ...)
     *
     * @param {object} modelSchema - model data
     * @return {boolean} valid or invalid.
     */
    areNonModelSchemaFieldsValid(modelSchema) {
        let field, valid = true, _field;
        for (_field in this.nonFormSchemaFields) {
            field = this.nonFormSchemaFields[_field];

            if(field.notAllowed) continue; // skip validation when field is not configured

            // SR form validation takes care of attachment_ids validation; so excluding SR attachments
            if (field.required && !modelSchema[field.name]?.length &&
                ((this.moduleConfig.module !== 'service_request') || (field.name !== 'attachments'))) {
                set(field, 'inValid', true);
                valid = false;
            }

            /**
             * Additional fields validation needed ?
             *
             * Ex: `Attachments` field
             * - If marked invalid in above step, double check once with other attachment types,
             *   before returning the final result as `invalid`, reason being the model can have 3 types of attachments - local attachments, shared (via template) & cloud
             * - BR has to check the value presence in any of the attachment types, before marking the field as `invalid`
             */
            if (!valid && field.equivalentAttrs?.length) {
                let hasOtherEquivalentValue = false;

                 // Array based check is required for attachments
                if (field.name === 'attachments') {

                    // skip SR check (carried forward from above step)
                    if (this.moduleConfig.module === 'service_request') { continue; }

                    hasOtherEquivalentValue = field.equivalentAttrs.some((equivalentAttr) =>
                        isPresent(modelSchema[equivalentAttr]) && modelSchema[equivalentAttr].length > 0);
                }
                // else { /* other fields type and checks can go here */  }

                if (hasOtherEquivalentValue) {
                    set(field, 'inValid', false); // reset previous value
                    valid = true;
                }
            }
        }
        return valid;
    }

    /**
     * Execute BR validation rules (prior form submission)
     *
     * @param {object} modelSchema - model data
     * @return {boolean} valid or invalid.
     */
    executeValidationRules(modelSchema) {
        let hasExceptions = false,
            i;
        for (i = 0; i < this.rules.length; i++) {
            let rule = this.rules[i];
            if (rule.is_validation) {
                conditionalLogger.group(`Executing Rule: ${i + 1}) #${rule.id}`);

                let condition = rule.condition_data,
                    actionData = rule.action_data.action,
                    errorMsg = actionData[0]["name"],
                    isRuleConditionSatisfied = this._processConditions(condition, modelSchema, rule.id);

                if (isRuleConditionSatisfied) {
                    this.services.flashMessages.danger(errorMsg);
                    hasExceptions = true;
                    break;
                }
                conditionalLogger.groupEnd();
            }
        }

        if (!hasExceptions) {
            // remove alerts if any business rules validation errors present before
            this.services.flashMessages.clearMessages();
        }
        return hasExceptions;
    }

    /**
     * Business Rules Execution
     *
     * @param {object} formSchema - form fields
     * @param {object} modelSchema - model data
     * @param {string} trigger - model property(field) triggers the execution
     * @param {object} resetFieldStates
     * @param {function} callbackFn
     */
    execute(formSchema, modelSchema, trigger, resetFieldStates, callbackFn) {
        // do-nothing if trigger (field initiates the execution) is not present in the rules conditions
        if (trigger && !this._executionInitiators.has(trigger)) return;

        this.formFields = Array.isArray(formSchema) && formSchema.length && formSchema || formSchema.fields || [];

        if(this.moduleConfig.module == 'service_request' && this.services.currentAccount.hasTempFeature('itsm_sr_item_attachment')) { 
            if(!this.moduleConfig.allowAttachments && !this.formFields.length) return;
        } else if(!this.formFields.length){ 
            return;
        }

        if(resetFieldStates) {
            // revert changes made to form fields schema when _fieldStates is reset
            let key;
            for(key in this._fieldStates) {
                let sectionParent = this._fieldStates[key]?.sectionParent;
                let field = A(this.formFields).findBy('name', isPresent(sectionParent) ? sectionParent : key);

                if(isPresent(sectionParent) && field.fields?.length) {
                    field = field.fields && A(field.fields).findBy('name', key);
                }

                // restore the field property 'required' attribute before losing the pseudo state
                if(field && !field.required && this._fieldStates[key]?.isMandateBefore) {
                    set(field, 'required', true);
                }
            }

            this._fieldStates = {};
        } else {
            resetFieldStatesChoices(this._fieldStates);
        }

        this.actionProcessor = new ActionProcessor({
                formSchema: this.formFields,
                modelSchema,
                module: this.moduleConfig.module,
                moduleConfig: this.moduleConfig,
                trigger,
                services: this.services,
                fieldStates: this._fieldStates,
                nonFormSchemaFields: this.nonFormSchemaFields,
                prefix: this.moduleConfig.prefix.formSchema,
                bundleStates: this.bundleStates
        });

        if(this.moduleConfig.module === 'ticket') {
            set(modelSchema, 'bROnShowORHideAttachment', false);
        }

        this.rules.forEach((rule, index) => {
            if (!rule.is_validation) {
                const condition = rule.condition_data,
                    action = rule.action_data.action,
                    reverse = rule.is_reversible;
                // check if current rule is reversible or checking for pairs of rules of same id with reverse and no reverse
                const hasReverse = rule.is_reversible || (rule.id === this.rules[index - 1]?.id);

                conditionalLogger.group(`Executing Rule: ${index + 1}) #${rule.id} - Reversible: ${reverse}`);

                if (this._processConditions(condition, modelSchema, rule.id)) {
                    // process actions when condition satisfies
                    this.actionProcessor.processActions(action, false, hasReverse);
                } else if (reverse) {
                    // do reverse_actions
                    this.actionProcessor.processActions(action, true, hasReverse);
                }

                conditionalLogger.groupEnd();
            }
        });

        // apply processed Actions (derived fieldStates)
        try {
            this.actionProcessor.applyActions(this._lookupFieldActions);
        } catch(exception) {
            conditionalLogger.error('BR apply Actions exception: ', exception);
        }

        conditionalLogger.log('Final formSchema : ', deepCloneNestedObject(this.formFields));
        conditionalLogger.log('Final non formSchema fields: ', deepCloneNestedObject(this.nonFormSchemaFields));

        if (this.services.moduleService?.dynamicNFSFields) {
           conditionalLogger.log('Final dynamic non-formSchema fields : ', deepCloneNestedObject(this.services.moduleService?.dynamicNFSFields?.fields));
        }

        callbackFn?.(this);
    }

    /**
     * Apply look field BR action
     *
     * @param {string} field - field name
     * @param {Array} options - search data
     * @return {Array} options - BR applied
     */
    applyLookupFieldAction = (field, options) => {
        // check in both camelcased & snakecased field name
        const action = this._lookupFieldActions[field] || this._lookupFieldActions[decamelize(field)];
        if (action?.values) {
            conditionalLogger.group(`Executing lookup action: ${field}`);
            conditionalLogger.log('Action : ', action);
            conditionalLogger.log('Search Data : ', deepCloneNestedObject(options));

            // update options to have BR populate/remove
            setChoices(options, action.values, action.property === 'remove');

            conditionalLogger.log('Result : ', options);
            conditionalLogger.groupEnd();
        }

        return options;
    }

    _setFieldAction(field, fieldActions, prefix) {
        // lookup field overrideSearchResults - fieldActions callback
        if (field.customLookup) {
            fieldActions[prefix + field.name] = {
                overrideSearchResults: this.applyLookupFieldAction
            };
            if(this.moduleConfig.module === 'service_request' && prefix === ''){
                set(field, 'isBundleItemField', true);
            }
        }

        // copy initial fields state
        !field.required && this._originalFieldStates.optional.push(field.name);
        !field.editable && this._originalFieldStates.disabled.push(field.name);
        field.hidden && this._originalFieldStates.hidden.push(field.name);
        /* "requiredForClosure" attribute will not be modified after field change.
            Tracking them in "_closureRuleFieldStates" which will be used in "brModifiedFieldStates" for marking fields as optional
        */
        field.requiredForClosure && this._closureRuleFieldStates.push(field.name);
    }

    /**
     * set custom_lookup fields 'search - getDataFromUrl' - callback Action
     *
     * @param {object} formSchema - form fields
     * @param {object} fieldActions - form fieldActions
     * @param {string} prefix - field name prefix used for customField
     */
    setFieldActions(formSchema, fieldActions, prefix = '') {
        const formFields = Array.isArray(formSchema) && formSchema.length && formSchema || formSchema.fields || [];
        formFields.forEach(field => {
            this._setFieldAction(field, fieldActions, prefix);

            if (field.fieldClasses?.includes?.('section-parent-field')) {
                field.fields.forEach(_field => {
                    this._setFieldAction(_field, fieldActions, prefix);
                });
            }
        });
    }

    _renameFieldIfNeeded(brFieldStates) {
        /**
         * This additional data manipulation is for the modules,
         * which need the field name conversion (`responder_id` -> `agent_id` for the backend)
         *
         * Ex: PCR modules have it as `responderId` in all forms, but rename it to `agent_id` in their serializers
         * The same field renaming is required for BE JWT data also.
         */
        const fieldRenames = {
            'change': { 'responder_id': 'agent_id' }
            // Add more module specific field renames here
        };
        const module = this.moduleConfig.module;
        const renamesForModule = fieldRenames[module];

        if (!renamesForModule) return;

        const swapFieldName = (arr=[], oldName, newName) => {
            const index = arr.indexOf(oldName);
            index > -1 && (arr[index] = newName);
        };

        Object.entries(renamesForModule).forEach(([oldName, newName]) => {
            swapFieldName(brFieldStates.hidden, oldName, newName);
            swapFieldName(brFieldStates.excludes.optional, oldName, newName);
            swapFieldName(brFieldStates.excludes.hidden, oldName, newName);
            swapFieldName(brFieldStates.excludes.disabled, oldName, newName);
        });
    }

    /**
     * derive & get latest - 'field states' change map (difference b/w original and BR modified states)
     *
     * @param {number} formId - Payload key (Service Request Item ID)
     * @return {object} field state - BR modified field state
     */
    getFieldStates(formId) {
        const brFieldStates = brModifiedFieldStates({
            initialState: this._originalFieldStates,
            brState: this._fieldStates,
            module: this.moduleConfig.module,
            accountId: this.services.currentAccount.id,
            closureRuleFieldStates: this._closureRuleFieldStates,
            fieldSchema: this.services.moduleFields
        });

        if (brFieldStates && !isObjectEmpty(brFieldStates)) {
            return {
                hidden: brFieldStates.hidden,
                excludes: formId ? {[formId]: brFieldStates.validationExcludes} : brFieldStates.validationExcludes
            };
        }

        return {};
    }

    /**
     * derive & set latest - 'field states' change map (difference b/w original and BR modified states)
     *
     * @param {object} modelSchema - form payload
     * @param {number} formId - Payload key (Service Request Item ID)
     * @param {array} childItems(optional) - additional child items of the service request
     */
	setFieldStates(modelSchema, formId, childItems) {
        let brFieldStates = this.getFieldStates(formId);

        let sanitizeNames = (fieldStates) => {
            return (this.moduleConfig.module === 'service_request') ? srFieldNameSanitize(fieldStates) : fieldStates;
        }

        // To handle the case where `description` is not present as part of the given formSchema (ex: tkt detail props form),
        // but required in the BE request param `br_validation_excludes`
        // Ex : description marked as mandatory for closure of ticket, and not present in the ticket
        if (modelSchema.toggleDescForBR){
						if(this.moduleConfig.module === 'service_request') {
								!brFieldStates.excludes?.[formId]?.optional?.includes('description') && brFieldStates.excludes?.[formId]?.optional.push('description');
						} else {
								!brFieldStates.excludes?.optional?.includes('description') && brFieldStates.excludes.optional.push('description');
						}
        }

        this._renameFieldIfNeeded(brFieldStates);

        if (brFieldStates.hidden) {
            modelSchema['br_hidden_fields'] = sanitizeNames(brFieldStates.hidden);
            // SR service item
            setSrValidationExcludes(modelSchema, formId, brFieldStates, childItems);

						// Setting prototype js polluted object for JWT encode as expected by BE (JSON.stringify used inside JWT)
						Array.prototype.toJSON = Array.prototype.fs_toJSON;
            modelSchema['br_validation_excludes'] = JWT(sanitizeNames(brFieldStates.excludes));
						// Resetting back to original JSON.stringify method
						delete Array.prototype.toJSON;
            // to handle relationships like attachments
            modelSchema['br_validation_excludes_fields'] = sanitizeNames(brFieldStates.excludes);
        }
    }

    /**
     * This method will be used when field state needs to be updated externally
     * that supersedes BR scope, like life cycle in change module, etc
     *
     * @param {string} fieldName
     * @param {string} property
     * @param {string} value
     */
    updateFieldState(fieldName, property, value) {
        this._fieldStates[fieldName] &&
            (this._fieldStates[fieldName][property] = value);
    }

    /**
     * Check if BR applies on a field
     *
     * @param {string} fieldName - field name
     * @return {Boolean} value - Stating true or false
     */
    isBrAppliedOnField(fieldName) {
        return fieldName in this._fieldStates;
    }
}
