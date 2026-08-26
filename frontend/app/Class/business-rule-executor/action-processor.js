import { camelize } from '@ember/string';
import { set, get } from '@ember/object';
import { A, isArray } from '@ember/array';
import { isEmpty, isPresent } from '@ember/utils';

// Utils
import { deepCloneNestedObject, conditionalLogger, isObjectEmpty, curry } from 'freshservice/utils/common';
import FieldUtils from 'freshservice/utils/field-utils';
import { buildSectionFieldChoices } from 'freshservice/utils/form-field-utils/section-fields';
import nestedBuilder from 'freshservice/utils/construct-nested-field-choices';
import {
  setChoices, setNestedChoices,
  setFormservNestedChoices, combinePopulateRemoveActions
} from 'freshservice/utils/business-rule-executor';

// Constants
import { LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { fetchGroups, recalculateAgentsByGroup } from 'freshservice/constants/common/form-callbacks/common';
import {
  customFieldModuleFieldsNameMap as fieldNameMap, BR_REVERSE_STATES,
  originalFieldsNameMap, namingMap, nonFormFieldStateChangeMap,
  MOVE_FORM_PREFIX, GROUP_FIELD_NAMES, OWNER_FIELD_NAMES,
  GROUP_CHOICE_VALUE_PATH, OWNER_CHOICE_VALUE_PATH, BR_TASK_MODULES
} from 'freshservice/constants/business-rule-executor';
import { getFieldNameAlias } from 'freshservice/constants/module-view';
import { BUSINESS_AGENT_RESTRICTED_MODULES } from 'freshservice/constants/modules';
import { LIFECYCLE_SUPPORTED_MODULES, BR_STATES_BY_LC } from 'freshservice/constants/lifecycle-handler';
import { jsonStringify } from 'freshservice/utils/common';

// Custom utils
const strictStringEquals = (a, b) => a?.toString() === b?.toString();
const arrayContainsString = (strArr, value) => strArr.includes(value.toString());

/**
    In general when set options or remove options are performed, the options are checked against id or display id
    in certain cases value is checked, to handle that use case. We can use hascustomMatch
*/
const hasValueMatching = { ticket_type: true };
const checkIfFieldHasValueMatching = (name) => {
    if(name in hasValueMatching) return 'value';
    return undefined;
}

/**
 * Form field associated model-property mapping
 */
const FIELD_PROPERTY_MAPPING = {
    'approval_request': 'hideApprovalBtnForBR',
    'fulfill_request': 'hideFulfillReqBtnForBR',
    'attachment_ids': 'brAttachmentStateChanged'
};

/**
 * Tab field property mapping for BR actions (show/hide tabs)
 */
const HIDE_TAB_PROPERTY_MAP = {
    'config_item_ids': 'hideAssetTabforBR',
    'tasks': 'hideTaskTabforBR'
};

/**
 * @class ActionProcessor
 * @description Processes actions for BR systematically
 */
export default class ActionProcessor {
    /**
     * Creates an instance of BR rule Action Processor.
     *
     * @param {object} options.formSchema - form fields
     * @param {object} options.modelSchema - model data
     * @param {string} options.module - module name
     * @param {string} options.trigger - model property(field) triggers the execution
     * @param {object} options.services - { intl, currentAccount, currentUser, agentsGroups, moduleFields }
     * @param {object} options.fieldStates - field state map ('fields - properties' change tracer)
     * @param {object} options.nonFormSchemaFields - fields that are not part of form schema but BR has actions. ex: assets, attachments, etc
     * @param {string} options.prefix - contains field prefix (ex: cf_)
     * @param {object} options.bundleStates - contains each bundleitem state
     * @param {object} options.moduleConfig - module config object
     * @param {object} options
     */
    constructor(options) {
        let {
            formSchema, modelSchema, module, trigger,
            services, fieldStates, nonFormSchemaFields,
            prefix, bundleStates, moduleConfig = {}
        } = options;

        this.formSchema = formSchema;
        this.modelSchema = modelSchema;
        this.moduleConfig = moduleConfig;
        this.isBrEditForm = moduleConfig?.isBrEditForm || false;
        this.module = module;
        this._isSRModule = module === 'service_request';
        this.isChildTicket = moduleConfig.isChildTicket;
        this.isParentTypeIncident = moduleConfig.isParentTypeIncident;
        this.isParentTypeMajorIncident = moduleConfig.isParentTypeMajorIncident;
        this.trigger = trigger;
        this.services = services;
        this.fieldStates = fieldStates;
        this.nonFormSchemaFields = nonFormSchemaFields;
        this.prefix = prefix;
        this.bundleStates = bundleStates;
        this.onFieldStateChange = moduleConfig.onFieldStateChange;
        this.onModelPropertyUpdate = moduleConfig.onModelPropertyUpdate;
        this.getFormField = moduleConfig.getFormField;

        this.isLifecycleSupportedModule = LIFECYCLE_SUPPORTED_MODULES.includes(this.module);
    }

    /**
     * update modelSchema property and calls the callback passed from component
     */
    _updateModelProperty(modelSchema, fieldName, newValue, extras) {
      const oldValue = get(modelSchema, fieldName);
      const isValueChanged = isArray(oldValue) && isArray(newValue) ? jsonStringify(oldValue) !== jsonStringify(newValue) : oldValue !== newValue;

      if (isValueChanged) {
        set(modelSchema, fieldName, newValue);
        this.onModelPropertyUpdate?.(modelSchema, fieldName, oldValue, newValue, extras);
      }
    }

    getDynamicNFSField(fieldName) {
        const _fieldName = fieldName.replace(this.prefix, ''); // Ex: 'customFields.cfp_global_custom_planning_field_1' -> 'cfp_global_custom_planning_field_1'
        const dynamicNFSFields = this.services.moduleService?.dynamicNFSFields?.fields;

        return dynamicNFSFields?.[_fieldName] || dynamicNFSFields?.[`cf_${_fieldName}`];
    }

    /**
     * get field from nonFormSchemaFields || formSchema (& field.sectionFields)
     * @return {object} field.
     */
    _getField(fieldName) {
        // TODO: For SR, 'cf_' is stored in the DB itself, need to remove from the API itslef.
        // for tickets, formSchema field name is like "customFields.color", for SR, it is just "color"
        let verifyFieldNameMatch = (_field) => {
            return _field.name === fieldName ||
                (!_field.defaultField && (
                        (fieldName.includes(`${this.prefix}cf_`) && `${this.prefix}cf_${_field.name}` === fieldName) // if _field.name is color, compare as customField.cf_color
                        ||
                        (fieldName.includes(`${this.prefix}`) && `${this.prefix}${_field.name}` === fieldName) // ex: "customField.multi_agents_lookup"
                    )
                )
        }

        let field;
        if (fieldName === 'workspace_id') {
            // Move workspace case: workspace_id will not be part of the formSchema in edit forms
            field = this.formSchema.find(verifyFieldNameMatch) || this.nonFormSchemaFields[fieldName];
        } else {
            field = this.nonFormSchemaFields[fieldName] || this.formSchema.find(verifyFieldNameMatch);
        }

        if (!field) {
            const sectionFields = this.formSchema.filter(_field => _field.fieldClasses?.includes?.('section-parent-field'));
            sectionFields.forEach(sectionField => {
                sectionField.fields.forEach(_field => {
                    if (verifyFieldNameMatch(_field)) {
                        field = _field;
                    }
                });
            });

            if(this._isSRModule && fieldName.includes('bundleitem_')){
                field = this.bundleStates[fieldName.split('bundleitem_')[1]];
            }

            // Currently used in change new/details pages
            if(!field && !isObjectEmpty(this.services.moduleService?.dynamicNFSFields?.fields)) {
                field = this.getDynamicNFSField(fieldName);
            }
        }

        if(!field && fieldName === 'department_id'){ // different name is used for Edit sidemodal
            field = this.formSchema.find(_field => _field.name === 'departmentId');
        }

        return field;
    }

    /**
     * Compares current and updated (with current BR action) field choices/fields
     * @return {boolean} hasChange or not.
     */
    _hasChange(current, update) {
        // TODO: find a optimal way to check difference
        // note: .replace(/:(\d+)([,}])/g, ':"$1"$2') is to replace the integer to string conversion; eg, matching 1, OR 1} to "1"
        return JSON.stringify(current).replace(/:(\d+)([,}])/g, ':"$1"$2') != JSON.stringify(update).replace(/:(\d+)([,}])/g, ':"$1"$2');
    }

    /**
     * Checks if field is hidden, a custom field and model is new
     */
    _canRemoveValue(field) {
        // Skip formula fields - they are computed read-only values, not user input
        // Their value should be preserved (or recalculated), not cleared
        if (field.inputType === 'formula-field') return;

        // applicable only for pages where the model is new
        if(this.modelSchema.isNew && field.hidden && ((isPresent(field.defaultField) && !field.defaultField) || field.custom)) {
            let fieldName = this._isSRModule ? `${this.prefix}${field.name}` : field.name;

            if (field.inputType === 'file-field') {
                const attachments = get(this.modelSchema, fieldName);
                if (attachments?.length) {
                    attachments.clear();
                    this.onModelPropertyUpdate?.(this.modelSchema, fieldName, attachments, attachments);
                }
            } else {
                this._updateModelProperty(this.modelSchema, fieldName, undefined);
                if (!field.isNestedField && field.inputType === 'power-select-dependent-field') {
                    this._removeSectionFieldChildValues(field);
                }
            }
        }
    }

     _removeSectionFieldChildValues(field) {
        if (field.fields?.length) {
            field.fields.forEach(sectionField => {
                let fieldName = this._isSRModule ? `${this.prefix}${sectionField.name}` : sectionField.name;
                this._updateModelProperty(this.modelSchema, fieldName, undefined);

                if (sectionField.isNestedField) {
                    this._removeNestedFieldChildValues(sectionField);
                }
            });
        }
    }

    /**
     *  Resets the nested child levels of a given nested field, on the modelSchema to `undefined`, recursively
     */
    _removeNestedFieldChildValues(nestedField) {
        if (nestedField) {
            let fieldName = this._isSRModule
                ? `${this.prefix}${nestedField.name}`
                : (nestedField.defaultField ? camelize(nestedField.name) : nestedField.name);
            this._updateModelProperty(this.modelSchema, fieldName, undefined);

            let nextLevelChild = nestedField?.fields?.[0];
            this._removeNestedFieldChildValues(nextLevelChild);
        }
    }

     /**
     * Checks if should retain old value, for custom field when field is shown and form is edit
     */
    // TO DO: Looks like we can remove this method, as _canRemoveValue is updating only for new cases
      _canRetainValue(field) {
        // applicable only for pages where the model is new
        if(this.isBrEditForm && !field.hidden && isPresent(field.defaultField) && !field.defaultField) {
            let valueBefore = this.services.currentEntity?.[field.name]
            if(isPresent(valueBefore)) {
                this._updateModelProperty(this.modelSchema, field.name, valueBefore);
            }
        }
    }

    /**
     * Set required, hidden states for nested fields (eg. Category)
     */
     _handleNestedFieldStates(field, property, value) {
        if (field.fields?.length) {
            const nestedField = this._isSRModule ? field.fields.firstObject : field.fields[0];
            set(nestedField, property, value);

            this._setFieldStateProp(nestedField, property, value);
            this._handleNestedFieldStates(nestedField, property, value);
            this._canRemoveValue(nestedField);
            this._canRetainValue(nestedField);
        }
    }

    _setFieldStateProp(field, property, value) {
        let fieldName = field.formservFieldName || field.name;
        if (!this.fieldStates[fieldName]) this._initiateFieldState(fieldName, field);

        this.fieldStates[fieldName][property] = value;
    }

    _setBRChoicesToModel(field, choiceKey, BRChoices){
        const fieldChoices = get(field, choiceKey);
        // Note: .internalModel check is used to identify original object of formserv field when its choices are not altered
        if(fieldChoices?.internalModel || this._hasChange(fieldChoices, BRChoices)) {
            set(field, choiceKey, BRChoices);
        }
    }

    /**
    * Sets the field state to mandatory or non-mandatory
    */
    _setRequiredState(fieldState, required) {
        fieldState['requiredStateModifiedByBR'] = true;//Will be used to identity if the field was marked required by BR rule or was mandated by default in the form(ex: required on closure/submit)
        fieldState.required = required;
    }

    /**
    *isMandateBefore is to track the existing required state before disabling/hiding the field
    */
    _setIsMandateBefore(fieldState, mandateBefore) {
        fieldState.isMandateBefore = mandateBefore;
    }

    /**
     * This function is called for mandate/non-mandate,hide/show,enable/disable actions
     * handles required state & modifies it based on other configs(hide/show,enable/disable,isMandateBefore)
     * markMandatory - will have value when the current action is setting required/unrequired
     */
    _handleRequiredState(fieldState, markMandatory) {
        const isDisabledOrHidden = (fieldState.hidden || !fieldState.editable);
        if(isDisabledOrHidden) { // when field is hidden or non-editable
            if(markMandatory !== undefined) {//current rule is dealing with mandate/unmandate action
                this._setRequiredState(fieldState, false);//field cant be mandated since it is hidden/disabled
                this._setIsMandateBefore(fieldState, markMandatory);//storing the current rule's mandatory intention
            }
            else {//current rule is dealing with hide/show or enable/disable action
                this._setIsMandateBefore(fieldState, (fieldState.required || fieldState.isMandateBefore));// field is mandatory || field was mandated much earlier and was un-mandated in previous rule due to being hidden/disabled
                fieldState.required && this._setRequiredState(fieldState, false);//if field is mandatory, unmandating it due to being hidden/disabled
            }
        } else { //when field is shown and is editable
            if(markMandatory !== undefined) {//current rule is dealing with mandate/unmandate action
                this._setRequiredState(fieldState, markMandatory);//required state set based on the current rule
            } else {//current rule is dealing with hide/show or enable/disable action
                if(fieldState.isMandateBefore){ // if the field was mandatory before and was unmandated in previous rule due to hide/disable and now the current rule has made the field shown & editable
                    this._setRequiredState(fieldState, true);
                    this._setIsMandateBefore(fieldState, false);// might not be needed
                }
            }
        }
    }

    /**
     * initiate shadow field State with field action properties to apply to field finally
     * @param {string} name - rule action name (explicitly passed to avoid conflict with nonFormSchemaFields name mapping)
     * @param {object} field - form field
     * @param {boolean} hasReverse
     * @return {object} fieldState.
     */
    _initiateFieldState(name, field, hasReverse) {
        this.fieldStates[name] = {
            hidden: field.hidden,
            editable: field.editable,
            required: field.required,
            sectionParent: field.sectionParent,
            choices: [],
            hasReverse // adding reversal to prevent resetting of choices if auto-reversal is unchecked.
        }
        return this.fieldStates[name];
    }

    /**
     * Returns true if the field (on which BR is going to operate on) has conflict with Lifecycle (action is restricted by CLC)
     */
    _checkConflictWithLifeCycle(fieldName, action) {
        if (!this.isLifecycleSupportedModule) return null;

        const lifecycleHandler = this.modelSchema?.lifecycleHandler;
        if (!lifecycleHandler) return null;

        const clcConflictState = lifecycleHandler.checkLifeCycleConflict?.(fieldName, action);
        return clcConflictState;
    }

    /**
     * * Curried function to assess CLC (Change Lifecycle) approval for a given business rule action.
     * * Acts as a pre-check for the Br field state update.
     * * Br action will be executed only if it is allowed by life cycle in applicable cases
     * * Also, safe-updates the field state based on the life cycle conflict state
     *
     * @param {Object} brAction - The business rule action object.
     * @param {boolean} reversal - Indicates if the action is a reversal.
     * @param {Object} fieldState - The state of the field.
     * @param {string} fieldName - The name of the field.
     * @param {Function} brActionHandler - The handler function for the business rule action.
     */
    _assessCLCApprovalCurried = curry((brAction, reversal, fieldState, fieldName, brActionHandler) => {

        // * 1. Execute Br action & return, if lifecycle is not supported !
        if (!this.isLifecycleSupportedModule) {
            brActionHandler();
            return;
        }

        // * 2. Check if the action is permitted or not, & set fieldState accordingly

        const property = reversal ? BR_REVERSE_STATES[brAction.property] : brAction.property;
        const clcConflictState = this._checkConflictWithLifeCycle(fieldName, property);

        // * 2.1 Execute Br action & return, if lifecycle handler is not attached on the model schema, though module supports it
        // (implying that lc is not active in the current page)
        if(!clcConflictState) {
            brActionHandler();
            return;
        }

        // * 2.2. CLC permitted action ?
        const { allowAction, clcActions } = clcConflictState;

        conditionalLogger.log(`[BR][CLC conflict check] field=${fieldName} + br-action=${brAction.property}, clcConflictState: `, { allowAction, clcActions });

        // * 2.3. CLC permits, execute BR action !
        allowAction && brActionHandler();
        clcActions?.forEach((action) => (fieldState[action] = BR_STATES_BY_LC[action]));
    });

    /**
     * Derive field state (field property change tracer map)
     * @param {object} brAction - Br action object
     * @param {boolean} reversal - Is reversal action ?
     * @param {object} fieldState - Br field state object
     * @param {string} fieldName - Field name
     */
    _deriveFieldState(...args) {
        const [ brAction, reversal, fieldState /*, fieldName*/ ] = args;
        const _process = this._assessCLCApprovalCurried(...args);

        switch (brAction.property) {
            case 'unmandate':
                _process(() => {
                    this._handleRequiredState(fieldState, reversal);
                });
                break;
            case 'mandate':
                _process(() => {
                    this._handleRequiredState(fieldState, !reversal);
                });
                break;
            case 'hide':
                _process(() => {
                    fieldState.hidden = !reversal;
                    this._handleRequiredState(fieldState);
                });
                break;
            case 'show':
                _process(() => {
                    fieldState.hidden = reversal;
                    this._handleRequiredState(fieldState);
                });
                break;
            case 'enable':
                _process(() => {
                    fieldState.editable = !reversal;
                    this._updateEditableStateByChangeLifeCycle(fieldState);
                    this._restrictEditableStateForArchivedEntities(fieldState);
                    this._handleRequiredState(fieldState);
                });
                break;
            case 'disable':
                _process(() => {
                    fieldState.editable = reversal;
                    this._updateEditableStateByChangeLifeCycle(fieldState);
                    this._handleRequiredState(fieldState);
                });
                break;
            case 'populate':
            case 'remove':
                _process(() => {
                    if (!reversal) {
                        if (brAction.property === 'populate') {
                            fieldState.choices = [];
                        }
                        fieldState.choices.push({
                            property: brAction.property,
                            values: new Set(brAction.values)
                        });
                    }
                    fieldState['reversal'] = reversal;
                    this._updateEditableStateByChangeLifeCycle(fieldState);
                });
                break;
        }
    }

    get isITChildTicket() {
        return this.module === 'ticket' && this.services.currentAccount.isMultiWorkspaceMode && this.isChildTicket && (this.isParentTypeIncident || this.isParentTypeMajorIncident);
    }

    _workspacesToShow(choices) {
        if(this.isChildTicket){
            const incidentWorkspaces = this.services.currentAccount.incidentEnabledWorkspaces;
            if (this.isITChildTicket) {
              if (this.isParentTypeIncident) {
                return choices.filter((ws) => incidentWorkspaces.includes(+ws.id));
              } else if (this.isParentTypeMajorIncident) {
                const majorIncidentWorkspaces =
                  this.services.currentAccount.majorIncidentEnabledWorkspaces;
                return choices.filter((ws) =>
                  majorIncidentWorkspaces.includes(+ws.id)
                );
              }
					  }
            else if(this.module === 'change'){
                const allowedWorkspaces = this.services.currentUser.userData.privileged_workspaces['create_changes'];
                return choices.filter(ws => allowedWorkspaces.includes(ws.id));
            }
            else
                return choices.filter(ws => !incidentWorkspaces.includes(+ws.id));
        }
        return choices;
    }

    /**
     * processActions for fields (including nonFormSchemaFields)
     */
    processActions(actions, reversal = false, hasReverse) {

        conditionalLogger.log('Actions : ', actions);

        actions.forEach(action => {
            action.name.forEach(name => {
                let stateChangeListner = nonFormFieldStateChangeMap[name];

                // 'action name - field name' conflict fix
                name = namingMap[this.module]?.formSchemaFields[name] || namingMap.formSchemaFields[name] || name;

                if (name === 'description') {
                    // To toggle description field in UI + to add `description` attribute into `br_validation_excludes` param in `setFieldStates()`
                    if (action.property === 'show') {
                        this._updateModelProperty(this.modelSchema, 'toggleDescForBR', reversal);
                    } else if (action.property === 'hide') {
                        this._updateModelProperty(this.modelSchema, 'toggleDescForBR', !reversal);
                    }
                }
                else if (FIELD_PROPERTY_MAPPING[name]) {
                    if(this.module === 'ticket' && name === 'attachment_ids' && ['show', 'hide'].includes(action.property)) {
                        //In ticket detail, if ticket has business rules to hide or show attachment, it should apply to requested items irrespective of its business level
                        this._updateModelProperty(this.modelSchema, 'bROnShowORHideAttachment', true);
                    }
                    this._updateModelProperty(this.modelSchema, FIELD_PROPERTY_MAPPING[name], !reversal);
                }
                // As the attributes here are used to just listen to state change, directly reversing the boolean values
                else if (stateChangeListner) {
                    this._updateModelProperty(this.modelSchema, stateChangeListner, !this.modelSchema[stateChangeListner]);
                }
                else if (HIDE_TAB_PROPERTY_MAP[name]) {
                    const hideTab = HIDE_TAB_PROPERTY_MAP[name];
                    
                    if (name === 'config_item_ids') {
                        this._updateModelProperty(this.modelSchema, 'brAssetStateChanged', !reversal);
                    }

                    // Temp fix due to MultitabNav not getting reacted to tabs array
                    if (action.property === 'show') {
                        this._updateModelProperty(this.modelSchema, hideTab, reversal);
                    } else if (action.property === 'hide') {
                        this._updateModelProperty(this.modelSchema, hideTab, !reversal);
                    }
                }

                if (this.trigger !== name) {
                    const field = this._getField(name);

                    if (field) {
                        const fieldState = this.fieldStates[name] || this._initiateFieldState(name, field, hasReverse);

                        if (isPresent(field.changeLifeCycleStatusField)) {
                            fieldState.changeLifeCycleStatusField = field.changeLifeCycleStatusField;
                        }

                        this._deriveFieldState(action, reversal, fieldState, name);

                        if (this._isSRModule && name.includes('bundleitem_')) {
                            this.bundleStates[name.split('bundleitem_')[1]] = this.fieldStates[name];
                        }

                        this.processActionsForDynamicNonFormSchemaFields(name);
                    }
                }
            });
        });

        conditionalLogger.log('fieldStates >>> ', deepCloneNestedObject(this.fieldStates));
        conditionalLogger.groupEnd();
    }

    // Currently used by resolution notes in ticket details page & planning fields in change new/details page, maintenance window in change details page
    processActionsForDynamicNonFormSchemaFields(actionFieldName) {

        if(isObjectEmpty(this.services.moduleService?.dynamicNFSFields?.fields)) return;

        let dynNFSField = this.getDynamicNFSField(actionFieldName);
        if(!dynNFSField) return;

        let { name } = dynNFSField;

        // 2. Update state - will get auto updated in UI via object reference
        this.services.moduleService?.dynamicNFSFields?.updateDynamicNFSFieldState(name, {
            ...this.fieldStates[actionFieldName]
        });
    }

    /**
     * applyActions for fields (including nonFormSchemaFields)
     *
     * @param {object} lookupFieldActions - BR action data map to apply on lookup search
     */
    applyActions(lookupFieldActions) {

        let fieldName = null;
        for (fieldName in this.fieldStates) {
            const field = this._getField(fieldName);

            if (!field) continue;

            const fieldState = this.fieldStates[fieldName];

            // (1) hidden, editable, required
            ['hidden', 'editable', 'required'].forEach(property => {
                if (field[property] !== fieldState[property]) {

                  set(field, property, fieldState[property]);

                  if(['required', 'hidden'].includes(property)) {
                      this._canRemoveValue(field);

                    this._canRetainValue(field); // Edit form specific

                      if (field.isNestedParent || field.isNestedField && field.inputType === 'power-select-dependent-field') {
                          this._handleNestedFieldStates(field, property, fieldState[property]);
                      }
                  }

                  this.onFieldStateChange?.(field, property, fieldState[property]);
                }
            });

            // (2) populate, remove choices
            if (fieldState.choices.length || fieldState.reversal) {
                if (fieldState.changeLifeCycleStatusField) continue;

                if (fieldName === 'workspace_id' && field.category === 'move_workspace') {
                    set(field, 'choices', fieldState.choices);
                    continue;
                } else if (field.customLookup) {
                    // set field lookupFieldActions
                    const { property, values } = combinePopulateRemoveActions(fieldState.choices);
                    if(this._isSRModule){
                        let fieldNamePrefix = '';
                        if(field.isBundleItemField) { // incase of bundle lookup fields, prefix is not used in addon
                            if(fieldName.includes(`${this.prefix}cf_`)) {
                                fieldNamePrefix = `${this.prefix}cf_`;
                            } else if(fieldName.includes(this.prefix)) {
                                fieldNamePrefix = `${this.prefix}`;
                            }
                        }else {
                            fieldNamePrefix = 'cf_';
                        }

                        lookupFieldActions[fieldName.replace(fieldNamePrefix, '')] = { property, values, reversal: fieldState.reversal };
                    }
                    else
                        lookupFieldActions[fieldName] = { property, values, reversal: fieldState.reversal };

                    // update model selectedValue based on latest options
                    this._updateLookupFieldSelectedState(fieldName, property, values);
                } else {
                    // (2.1) 'field name - module fields name' conflict fix
                    let fieldName = namingMap[this.module]?.moduleFields?.[field.name] || namingMap.moduleFields[field.name] || field.name;
                    if (field.formSource === 'move_workspace') {
                        fieldName = namingMap.moveWorkspace.moduleFields[field.originalName] || namingMap.moduleFields[field.originalName] || field.originalName;
                    }
                    const nested = (field.isNestedParent || field.isNestedField);
                    const isSectionField = !this._isSRModule && (field.fieldClasses === 'section-parent-field');
                    let choices, fields;

                    // (2.2) clone fieldSrcCopy
                    let fieldSrcCopy;
                    if(this._isSRModule){
                        fieldSrcCopy = deepCloneNestedObject(this.services.moduleFields.find(field => field.name === fieldName ));
                    } else {
                        const finalFieldName = fieldNameMap[fieldName]
                        || (originalFieldsNameMap[this.module] && get(originalFieldsNameMap[this.module], fieldName))
                        || fieldName;
                        
                        const targetField = this.getFormField
                            ? this.getFormField(finalFieldName)
                            : this.services.moduleFields.getFormField(finalFieldName, this.module);

                        // Safe check added to avoid any accidental script breakages
                        // due to any non-present values (unsupported in BR set/remove options) occurring in the current iteration.
                        if (!targetField) continue;

                        fieldSrcCopy = deepCloneNestedObject(targetField);

                        /**
                         * - If CLC is active for a model & when a BR trying to update the `Status` field,
                         *      --> Rely only on the field choices from Lifecycle's current status transition data and not from MF service.
                         *
                         * - This is to strictly avoid any accidental population of all/irrelevant choices
                         *      in Status dropdown that will end up defeating CLC's purpose.
                         *
                         * Example: CLC : Type = Minor, Possible CLC transition : `A` --> `[B,C]`
                         *  BR 1 : On condition X, setOptions `[B, X, Y]` or `[B]` on `Status` field
                         *      --> Status dropdown = `[A, B]`
                         *  BR 2 : On condition Y, setOptions `[X]` on Status field (non-existent case)
                         *      --> Status dropdown = Empty
                         * BR 3 : On condition Z, removeOptions `[B]` on Status field
                         *      --> Status dropdown = `[A,C]`
                         */
                        if (isPresent(this.modelSchema.stateFlowId) && fieldName === 'status') {
                            const possibleStatuses = this.services.moduleService?.nextPossibleStatusStates;
                            fieldSrcCopy.choices = isPresent(possibleStatuses) ? deepCloneNestedObject(possibleStatuses) : [];
                        }

                        FieldUtils.modifyChoicesForField(fieldSrcCopy.choices, finalFieldName, this.services.intl);
                    }

                    // (2.3) set agentsGroups, location lookup choices; default is empty
                    let wsId = this.modelSchema.workspaceId;
                    if (field.formSource === 'move_workspace') { // manual handling
                        wsId = this.modelSchema[`${camelize(MOVE_FORM_PREFIX)}WorkspaceId`];
                    }
                    const fieldTypeOrName = fieldSrcCopy.fieldType || fieldSrcCopy.name;
                    if (GROUP_FIELD_NAMES.includes(fieldTypeOrName) && !fieldSrcCopy.choices.length) {
                        const optionValuePath = this.moduleConfig.groupChoiceValuePath || GROUP_CHOICE_VALUE_PATH[this.module] || 'value';
                        fieldSrcCopy.choices = fetchGroups(this.services, wsId, optionValuePath);
                    } else if (OWNER_FIELD_NAMES.includes(fieldTypeOrName) && !fieldSrcCopy.choices.length) {
                        let groupField = this.getFormField
                            ? this.getFormField('group_id') :
                            this.services.moduleFields[`${this.module}FormFields`].findBy('fieldType', 'default_group');
                        let modelGroupAttrName = getFieldNameAlias()[groupField.name] || groupField.name;
                        let modelGroupValue = this.modelSchema[camelize(modelGroupAttrName)];
                        if (field.formSource === 'move_workspace') {
                            modelGroupValue = this.modelSchema[`${camelize(MOVE_FORM_PREFIX)}GroupId`];
                        }

                        const restrictBusinessAgents = this.services.workspaces?.getWorkspacePropertyById(wsId, 'isBizAgentsRestricted')
                            || BUSINESS_AGENT_RESTRICTED_MODULES.includes(this.module);

                        const optionValuePath = this.moduleConfig.ownerChoiceValuePath || OWNER_CHOICE_VALUE_PATH[this.module] || 'value';
                        fieldSrcCopy.choices = recalculateAgentsByGroup(
                          { ...this.services, restrictBusinessAgents, module: this.module }, +modelGroupValue,
                          optionValuePath, false, wsId
                        );
                    } else if ((fieldSrcCopy.lookupConfig || fieldSrcCopy.field_options)?.data_source &&
                        LOOKUP_DATA_SOURCE_MAP[(fieldSrcCopy.lookupConfig || fieldSrcCopy.field_options).data_source] === 'locations') {
                        fieldSrcCopy.choices = this.services.locationsService.choices;
                    } else if (isSectionField) {
                        fieldSrcCopy.choices = buildSectionFieldChoices(fieldSrcCopy);
                    } else if (fieldTypeOrName === 'workspace_id' && BR_TASK_MODULES.includes(this.module) && this.moduleConfig.fetchWorkspaces) {
                        // Handle workspace field for task modules - unlike ticket/change, task form fields
                        // don't have workspace choices from the API, they are computed dynamically in the component
                        fieldSrcCopy.choices = this.moduleConfig.fetchWorkspaces();
                    }

                    // (2.4) update fieldSrcCopy choices to have BR populate/remove
                    fieldState.choices.forEach(action => {
                        if (nested) {
                            if(this._isSRModule){
                                setFormservNestedChoices(fieldSrcCopy, action.values, action.property === 'populate');
                                if(fieldSrcCopy.required) {//if nested parent is required and set/remove options is performed due to BR -> including the level 2 & level 3 dropdown in br_excludes
                                    this._setFieldStateProp(get(field, 'fields.firstObject'), 'required', false);
                                    if(get(field, 'fields.firstObject.fields.firstObject')){
                                        this._setFieldStateProp(get(field, 'fields.firstObject.fields.firstObject'), 'required', false);
                                    }
                                }
                            }
                            else{
                                setNestedChoices(fieldSrcCopy, action.values, action.property);
                            }
                        } else {
                            setChoices(fieldSrcCopy.choices || [], action.values, action.property === 'remove', checkIfFieldHasValueMatching(fieldSrcCopy.name));
                        }
                    });

                    // (2.5) construct Field/NestedField Choices
                    if (nested) {
                        if(this._isSRModule){
                            this._setBRChoicesToModel(field, 'getChoices', fieldSrcCopy.choices);// level 1
                            this._setBRChoicesToModel(field, 'fields.firstObject.getChoices', fieldSrcCopy.fields[0].choices);// level 2
                            if(fieldSrcCopy.fields[0].fields[0]){// level 3
                                this._setBRChoicesToModel(field, 'fields.firstObject.fields.firstObject.getChoices', fieldSrcCopy.fields[0].fields[0].choices);
                            }

                            // TODO: Handling of `set_options` for SR nested fields SR goes here !

                            continue;
                        }

                        let nestedChoices = { level1: [], level2: [], level3: [] };
                        nestedChoices = nestedBuilder.constructNestedFieldChoices(fieldSrcCopy.choices, nestedChoices);

                        // set choices of level1
                        choices = A(nestedChoices.level1);

                        // set choices of level2, level3
                        fields = deepCloneNestedObject(field.fields);
                        // has second level
                        if(isPresent(fields[0])) {
                            fields[0].getChoices = A(nestedChoices.level2);
                            // has third level
                            if(isPresent(fields[0].fields[0])) {
                                fields[0].fields[0].getChoices = A(nestedChoices.level3);
                            }
                        }
                    } else {
                        // Source field options in ticket and Change type field options in Change modules can be disabled from field manager
                        // In form fields api response, both enabled and disabled fields will be sent with additional attribute visible:true/false
                        // BR set/remove option should consider only enabled choices
                        if (['source', 'change_type'].includes(fieldSrcCopy.name) && fieldSrcCopy.defaultField) {
                            choices = fieldSrcCopy.choices.filter(choice => choice.visible);
                        } else {
                            if(field.name === 'workspace_id' && this.module === 'change'){
                                choices = this._workspacesToShow(fieldSrcCopy.choices);
                            }
                            else{
                                choices = fieldSrcCopy.choices;
                            }
                        }
                    }

                    // (2.6) set choices if change in current field.getChoices, computed choices
                    if (get(field, 'getChoices').internalModel || this._hasChange(get(field, 'getChoices'), choices)) {
                        set(field, 'getChoices', choices);
                    }

                    // (2.6.1) show/ hide close button  in quick action bar when BR applies
                    if (this.isBrEditForm && this.module === 'change' && fieldName === 'status' && this.services.moduleService ) {
                        this.services.moduleService.updatedStatusStatesByBR = choices;
                    }

                    // (2.7) set fields if change in current field.fields, computed fields
                    if (fields && this._hasChange(get(field, 'fields'), fields)) {
                        set(field, 'fields', fields);
                    }

                    // (2.8) find if current choice(s) exist in the `field.choices` - for dropdowns (top level & inside section)
                    const { inputType, isNestedField } = field;
                    const isDropdown = (inputType === 'power-select-field');
                    const isDependentDropdown = (inputType === 'power-select-dependent-field');
                    const isDropdownInsideSection = (isDependentDropdown && !isNestedField); // nested dd inside section
                    const isNestedDropdownField = (isDependentDropdown && isNestedField);    // nested dd parent L1
                    const isMultiSelectDropdown = (inputType === 'multi-select-dropdown-field');
                    const isAnyDropdown = isDropdown || isDropdownInsideSection || isNestedDropdownField || isMultiSelectDropdown;

                    const handleDropdownType = (field) => {

                        if (!field) return;

                        // (a). Get current value
                        let modelSchemaFieldName;
                        if (this._isSRModule) {
                            modelSchemaFieldName = this.prefix + field.name;
                        }
                        else {
                            modelSchemaFieldName = (field.defaultField ? camelize(field.name) : field.name);
                        }
                        let currentChoice = get(this.modelSchema, modelSchemaFieldName);
                        let currentChoiceIndex = -1;
                        let isMultiSelectDDWithArrayChoices = isMultiSelectDropdown && isArray(currentChoice);
                        const isSectionField = field.fieldClasses === 'section-parent-field';

                        // (b). Check presence in the available choice list
                        if (isPresent(currentChoice)) {
                            let _finderFn = null;

                            if (isMultiSelectDDWithArrayChoices) {
                                currentChoice = currentChoice.map(c => c.toString()); // safe map

                                // Multi select dropdowns (just setting `0` to denote the presence alone)
                                _finderFn = (attr) => field.getChoices?.some((choice) => arrayContainsString(currentChoice, choice[attr])) ? 0 : -1;
                            } else {
                                // Single select dropdowns (get actual index)
                                _finderFn = (attr) => field.getChoices?.findIndex((choice) => strictStringEquals(currentChoice, choice[attr]));
                            }

                            currentChoiceIndex = _finderFn(field.optionValuePath);
                            currentChoiceIndex = isPresent(currentChoiceIndex) ? currentChoiceIndex : -1; // safe reset
                        }

                        // (c). Reset if not present/invalid
                        if(currentChoiceIndex === -1) {
                            if(this.isBrEditForm) {
                                if(field.defaultField && !field.allowNull && isPresent(field.getChoices)) {
                                    let fieldValue = field.getChoices[0][field.optionValuePath];
                                    this._updateModelProperty(this.modelSchema, modelSchemaFieldName, fieldValue, { setOrRemoveOptions: true });
                                }
                            } else {
                                // set the first value as default value or undefined
                                let fieldValue = ((this._isSRModule || field.allowNull) || isEmpty(field.getChoices)) ? undefined : field.getChoices[0][field.optionValuePath];
                                let fieldName = field.name;
                                if (field.formSource === 'move_workspace') {
                                    fieldName = field.originalName;
                                }
                                if(fieldName === 'workspace_id'){
                                    fieldValue = undefined;
                                }
                                this._updateModelProperty(this.modelSchema, modelSchemaFieldName, fieldValue, { setOrRemoveOptions: true });
                            }

                            if (isNestedDropdownField) {
                                // current nested level is invalid, so immediately reset next child level(s)
                                if(!this.isBrEditForm) {
                                    this._removeNestedFieldChildValues(field);
                                }
                            } else if (isSectionField) {
                                // current section field parent dd is invalid, so immediately reset all child fields
                                this._removeSectionFieldChildValues(field);
                            }
                        } else { // (d). If present, validate and set

                            // (d1). Check for value-overlap in multi-select, if present
                            if (isMultiSelectDDWithArrayChoices) {

                                const reduceBy = (attr) => currentChoice.reduce((res, val) => {
                                    isPresent(A(field.getChoices).findBy(attr, val.toString())) && res.push(val);
                                    return res;
                                }, []);

                                // Update modelSchema with valid values only, excluding invalid values
                                let fieldValue = reduceBy(field.optionValuePath);
                                isEmpty(fieldValue) && (fieldValue = undefined);

                                this._updateModelProperty(this.modelSchema, modelSchemaFieldName, fieldValue, { setOrRemoveOptions: true });
                            } else {

                                // (d2). Handle nested fields ?
                                if (isNestedDropdownField) {
                                    // current nested level is valid, check for next child level(s)
                                    handleDropdownType(field.fields?.[0]);
                                }
                            }
                        }
                    };

                    isAnyDropdown && handleDropdownType(field);
                }
            }
        }

        /**
         * For custom dropdown fields when the selected choice is removed by BR, but the selected value is present in the model. We can the set the model
         * values to null to prevent BR violation error from API. For that we require the final formschema in the serializer to perform the removal
         * of choices. To access the formschema it is set on the model.
         */
        this.modelSchema['form_schema'] = this.formSchema;
    }

    _updateEditableStateByChangeLifeCycle(fieldState) {
        if(fieldState.changeLifeCycleStatusField) {
            // when change lifecycle is matched need to explicitly disable status
            fieldState.editable = false;
        }
    }

    _restrictEditableStateForArchivedEntities(fieldState) {
        if(this.modelSchema.archived) {
            // Archived entities are always read only
            fieldState.editable = false;
        }
    }

    /**
     * update lookup field selected state
     * set null if no choices present post BR applied
     *
     * @param {string} fieldName - field name to fetch model value
     * @param {string} property - BR action property ('populate/remove')
     * @param {Array} values - BR action choices
     */
    _updateLookupFieldSelectedState(fieldName, property, brValues) {
        let selectedValue = get(this.modelSchema, fieldName);

        // set fieldName & selectedValue (with possible formats)
        if (!selectedValue) {
            selectedValue = this.modelSchema[camelize(fieldName)];
            if (selectedValue) {
                fieldName = camelize(fieldName);
            } else if (this._isSRModule) {
                fieldName = fieldName.replace('cf_', '');
                selectedValue = get(this.modelSchema, fieldName);
            }
        }

        if (property && selectedValue) {
            // multi lookup
            if (isArray(selectedValue) && selectedValue.length) {
                const validSelection = selectedValue.filter(_val => brValues.has(_val.id) === (property === 'populate'));
                if (validSelection.length) {
                    if (validSelection.length !== selectedValue.length) {
                        this._updateModelProperty(this.modelSchema, fieldName, validSelection);
                    }
                } else {
                    this._updateModelProperty(this.modelSchema, fieldName, undefined);
                }
            }
            // single lookup
            else if (selectedValue['id'] && !(brValues.has(selectedValue.id) === (property === 'populate'))) {
                this._updateModelProperty(this.modelSchema, fieldName, undefined);
            }
        }
    }
}
