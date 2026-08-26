import { A } from '@ember/array';
import { set } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { underscore } from '@ember/string';
import { pluralize } from 'ember-inflector';

import { DEFAULT_PLANNING_FIELDS } from 'freshservice/constants/changes/common';
import {
    LIFECYCLE_FOR_CHANGE_TYPE_URL,
    NON_FORM_MANDATORY_ITEMS,
    CAB_APPROVAL_LOCK_CONFIG,
    DESCRIPTION,
    MAINTENANCE_WINDOW,
    MAINTENANCE_WINDOW_ID,
    LC_VERSUS_FORM_SCHEMA_FIELD_NAME_MAPPING,
    PROPERTY_FORM_SCHEMA_EDIT_FORM_SCHEMA_MAPPING,
    EDIT_FORM_LIFECYCLE_FIELDS,
    LC_LOCKED_FIELDS_RESTRICTED_ACTIONS,
    LC_MANDATED_FIELDS_RESTRICTED_ACTIONS
} from 'freshservice/constants/lifecycle-handler';
import { conditionalLogger, isObjectEmpty } from 'freshservice/utils/common';

export default class LifecycleHandler {
    @tracked lifecycleData;

    // Transition data for current selected status
    @tracked currentStatusTransition = {};

    // All fields to be mandated by lifecycle - both field config and lifecycle combined(thats the response returned by API)
    @tracked fieldsToMandateByLifecycle = [];

    // Fields mandated only from lifecycle for any transition
    @tracked fieldsToMandateOnlyByLC = [];

    // Fields locked only from lifecycle for any status
    @tracked fieldsToLockByLifecycle = [];

    // Fields mandated via field manager
    @tracked mandatoryFieldsFromFieldConfig = [];

    constructor(lifecycleConfig, moduleConfig, dataHash) {
        this.lifecycleData = dataHash.lifecycleData;
        this.services = lifecycleConfig.services;
        this.moduleConfig = moduleConfig;
        this.prefix = this.moduleConfig.prefix.fieldName;
        this.module = this.moduleConfig.module;
        this.page = this.moduleConfig.page;
    }

    /**
     *
     * @param {object} formSchema - Eg: Change formschema
     * @param {object} modelSchema - ModelSchema of currentEntity. Eg: Change model data
     * @param {boolean} reExecute - true/false. True for re execution.
     * @param {object} lifecycleData - sent if re execution is required
     */

    execute(formSchema, modelSchema, reExecute = false, lifecycleData) {
        // If lifecycle api from module-change/details components resolves after lifecycle is initialized in property form
        // Have to re-execute lifecycle with the updated lifecycle data
        // reExecute and lifecycle params are passed only for re-execution
        if (reExecute)
            this.lifecycleData = lifecycleData;

        if (this.lifecycleData) {
            this.mandatoryFieldsFromFieldConfig = formSchema.fields.filter((field) => field.required === true)
            this.currentStatusTransition = this._getTransitionForCurrentStatus(modelSchema.status);
            this.updateStatusOptions(formSchema, modelSchema);
            this.lockFieldsBasedOnStatus(modelSchema, formSchema);
            this.mandateFieldsBasedOnStatus(modelSchema, formSchema);
        }
    }

    async getLifecycleDataByChangeType(modelSchema, callback) {
        let { changeType, workspaceId } = modelSchema;
        const url = this.services.intl.formatMessage(LIFECYCLE_FOR_CHANGE_TYPE_URL, {workspaceId: workspaceId, change_type: changeType});
        try {
            let lifecycleResponse = await this.services.fetch.request(url)
            if (!isObjectEmpty(lifecycleResponse.state_flow)) {
                await this.services.store.pushPayload({'changeLifecycles': [lifecycleResponse.state_flow]});
                this.lifecycleData = await this.services.store.peekRecord('change-lifecycle', lifecycleResponse.state_flow?.id, {adapterOptions: {workspaceId}});
            } else {
                this.lifecycleData = {};
            }
            callback?.(this.lifecycleData);
        } catch(error) {
            this.services.flashMessages.danger(this.services.intl.t('fs.errors.something_went_wrong'));
        }
    }

    // If any of the status present in lifecycle configuration is deleted from field manager,
	// change details page has to be transitioned to list as CLC for this change will not work as intended
    checkForDeletedStatusInLifecycle() {
        let isLifecycleHasDeletedStatus = this.lifecycleData?.stateList?.some(({ value }) => value === null);
        if (isLifecycleHasDeletedStatus) {
            this.services.flashMessages.danger(this.services.intl.t('fs.changes.errors.deleted_status_in_lifecycle'));
            this.services.router.transitionTo(`${pluralize(this.module)}.view`);
        }
    }

    updateFieldsAndStatesAfterFormSubmit(formSchema, modelSchema) {
        this.updateStatusOptions(formSchema, modelSchema);

        // reset fields mandated for previous status
        this._iterateFieldsToMandate(formSchema, false, modelSchema);

        // clear previous state mandatory data since next mandatory calculation will happen only after next status change.
        // Otherwise, in the mean time, if BR/MKP executes, conflicts will be checked with old data
        this.fieldsToMandateByLifecycle = [];
        this.fieldsToMandateOnlyByLC = [];
        this._updateValueInService('fieldsToMandateByLifecycle', []);
    }

    // Lock/Unlock form fields on page reload, on status change
    lockFieldsBasedOnStatus(modelSchema, formSchema) {
        // reset fields disabled for previous status
        this._iterateFieldsToLock(formSchema, true, modelSchema);
        this._updateValueInService('isCABApprovalLocked', false);
        this._updateValueInService('isDescLockedByCLC', false);

        this.fieldsToLockByLifecycle = this._fieldsToLock(modelSchema);

        // used for planning fields
        this._updateValueInService('fieldsToLockByLifecycle', this.fieldsToLockByLifecycle);

        // disable fields for current change status
        this._iterateFieldsToLock(formSchema, false, modelSchema);
    }

    // mandate/un-mandate fields on status transition
    mandateFieldsBasedOnStatus(modelSchema, formSchema) {
        // reset fields mandated for previous status
        this._iterateFieldsToMandate(formSchema, false, modelSchema);

        this.fieldsToMandateByLifecycle = this._fieldsToMandate(modelSchema);

        // used for planning fields
        this._updateValueInService('fieldsToMandateByLifecycle', this.fieldsToMandateByLifecycle);

        // mandate fields for changed status
        this._iterateFieldsToMandate(formSchema, true, modelSchema);
    }

    lockFieldsForEditForm(editFormSchema, modelSchema) {
        this._iterateFieldsToLockForEditForm(editFormSchema, false, modelSchema);
    }

    setLifeCycleData(lifecycleData) {
        this.lifecycleData = lifecycleData;
    }

    mandateFieldsForEditForm(editFormSchema, modelSchema) {
       this._iterateFieldsToMandateForEditForm(editFormSchema, true, modelSchema);
    }

    updateStatusOptions(formSchema, modelSchema) {
        this._resetStatusOptions(formSchema);

        if (!isObjectEmpty(this.lifecycleData)) {
            let currentStatus = modelSchema.status;
            this.currentStatusTransition = this._getTransitionForCurrentStatus(currentStatus);
            let toStateForCurrentStatus = this.currentStatusTransition ? this.currentStatusTransition.map(item => item.to_state) : [];

            let statusField = A(formSchema.fields).findBy('name', 'status');
            let filteredChoices = A(statusField.getChoices).filter(({ id }) => toStateForCurrentStatus.includes(parseInt(id))) || [];

            // Get current status object and push it to yop of status options array
            let currentStatusObj = A(statusField.getChoices).filter(({ id }) => parseInt(id) === currentStatus)[0];
            currentStatusObj && filteredChoices.unshift(currentStatusObj)

            set(statusField, 'getChoices', filteredChoices);
            this._updateValueInService('nextPossibleStatusStates', filteredChoices);
        } else {
            this.currentStatusTransition = {};

            // Restore choice list for the current status on the service reference, when CLC is not active for the selected type
            let filteredChoices = A(formSchema.fields).findBy('name', 'status').getChoices;

            this._updateValueInService('nextPossibleStatusStates', filteredChoices);
        }
    }

    _getTransitionForCurrentStatus(currentStatus) {
        return this.lifecycleData?.transitions?.[currentStatus];
    }

    _resetStatusOptions(formSchema) {
        let formFieldsHash =  this.services.moduleFields[`${this.module}FormFieldHash`];
        let statusField = A(formSchema.fields).findBy('name', 'status');
        set(statusField, 'getChoices', formFieldsHash.status?.choices);
    }

    _fieldsToLock(modelSchema) {
        let lockFieldsArray = [];

        if (isObjectEmpty(this.lifecycleData)) {
            conditionalLogger.log('[LcHandler] Fields to lock by LC :', lockFieldsArray);
            return lockFieldsArray;
        }

        let stateProperties = this.lifecycleData.stateProperties;
        let formFields =  this.services.moduleFields[`${this.module}FormFields`];

        const isPlanningField = (fieldType) =>
            DEFAULT_PLANNING_FIELDS.includes(fieldType.replace('default_', '')) || fieldType === 'planning_field';

        if (isObjectEmpty(stateProperties)) {
            conditionalLogger.log('[LcHandler] Fields to lock by LC :', lockFieldsArray);
            return lockFieldsArray;
        }

        let formSchemaNameForLCNameHash = LC_VERSUS_FORM_SCHEMA_FIELD_NAME_MAPPING[this.module];

        let lockFieldConfigIds = stateProperties.field_lock_config[modelSchema.status] || [];
        lockFieldConfigIds.forEach(field => {

            let fieldId = Object.keys(field)[0];
            let fieldName = Object.values(field)[0]

            // Handle approvals separately as it is not part of form fields
            if (fieldId == CAB_APPROVAL_LOCK_CONFIG) {
                // value on load
                this._updateValueInService('isCABApprovalLocked', true);
            } else {
                formFields.filter((field) => {
                    // For default planning fields, negative integer is used as ids in backend and same is returned in api response.
                    // So using fieldNAme to match default planning fields
                    if (field.id == fieldId || field.name == fieldName) {
                        if (field.name === DESCRIPTION) {
                            this._updateValueInService('isDescLockedByCLC', true);
                        }
                        lockFieldsArray.push({
                            id: field.id,
                            name: formSchemaNameForLCNameHash?.[fieldName] || fieldName,
                            custom_field: !field.defaultField,
                            planning_field: isPlanningField(field.fieldType) ? true : false,
                            maintenance_window: this._isMaintenanceWindow(fieldName) ? true : false
                        })
                    }
                })
            }
        });
        conditionalLogger.log('[LcHandler] Fields to lock by LC :', lockFieldsArray);

        return lockFieldsArray;
    }

    _fieldsToMandate(modelSchema) {
        let currentStatus = modelSchema.status;
        let mandateFieldsArray = [];

        if (isObjectEmpty(this.currentStatusTransition)) {
            this.fieldsToMandateOnlyByLC = [];
        }
        else {
            let formSchemaNameForLCNameHash = LC_VERSUS_FORM_SCHEMA_FIELD_NAME_MAPPING[this.module];

            this.currentStatusTransition.forEach((transition) => {
                let hasEntryCriteriaForCurrentStatus = transition.to_state === parseInt(currentStatus) && transition.entry_criteria !== null;
                if (hasEntryCriteriaForCurrentStatus) {
                    transition.entry_criteria.forEach((criteria) => {
                        // Exempt mandatory check for task completion and cab approval as those will be checked in backend in update property api call
                        if (!NON_FORM_MANDATORY_ITEMS.includes(criteria.name)) {
                            // For form fields
                            if (criteria.fields) {
                                Object.entries(criteria.fields).forEach(([key, value]) => {
                                    mandateFieldsArray.push({
                                        ...value,
                                        id: key,
                                        name: formSchemaNameForLCNameHash?.[value['name']] || value['name'],
                                        maintenance_window: this._isMaintenanceWindow(value['name']) ? true : false
                                    });
                                })
                            }
                            // For planning section fields
                            else {
                                //since we dont have planning fields in formSchema, returning name received from api response as it is
                                mandateFieldsArray.push({...criteria, planning_field: true});
                            }
                        }
                    })
                }
            });

            this.fieldsToMandateOnlyByLC = mandateFieldsArray.filter(item => {return !this.mandatoryFieldsFromFieldConfig.find(fld => fld.name == item.name)})
        }
        conditionalLogger.log('[LcHandler] Fields mandated by LC :', this.fieldsToMandateOnlyByLC);
        conditionalLogger.log('[LcHandler] Fields mandated by LC and Field config :', mandateFieldsArray);

        return mandateFieldsArray;
    }

    _updateValueInService(key, value) {
        this.services.changesService[key] = value;
    }

    _getFieldFromFormSchema(fieldName, formFields) {
        let verifyFieldNameMatch = (_field) => {
            return _field.name === fieldName ||
                (!_field.defaultField && (
                        (fieldName.includes(`${this.prefix}cf_`) && `${this.prefix}cf_${_field.name}` === fieldName) // if _field.name is color, compare as customField.cf_color
                        ||
                        (fieldName.includes(`${this.prefix}`) && `${this.prefix}${_field.name}` === fieldName) // ex: "customField.multi_agents_lookup"
                        ||
                        (fieldName.includes(`customFields.cfp_`) && `customFields.${_field.fieldName}` === fieldName) // ex: "customFields.cfp_custom_planning_field"
                    )
                )
        }

        return formFields.find(verifyFieldNameMatch);
    }

    _iterateFieldsToMandate(formSchema, mandate, modelSchema) {
        this.fieldsToMandateOnlyByLC.forEach((mandateField) => {
            if (mandateField.planning_field) {
                let planningFieldsList = this.services.changesService.planningFieldsList;
                this._mandateOrUnMandateFields(mandateField.name, mandate, planningFieldsList, modelSchema, true);
            } else if (mandateField.maintenance_window) {
                let maintenanceWindowField = this.services.changesService.maintenanceWindowField;
                this._mandateOrUnMandateFields(mandateField.name, mandate, maintenanceWindowField, modelSchema, true);
            } 
            else {
                this._mandateOrUnMandateFields(mandateField.name, mandate, formSchema.fields, modelSchema, false);
            }

            if (!mandate) {
                this._updateBrFieldState(modelSchema, mandateField.name, 'required', false);
            }
        });
    }

    _iterateFieldsToLock(formSchema, editable, modelSchema) {
        this.fieldsToLockByLifecycle.forEach((lockField) => {
            if (lockField.planning_field) {
                let planningFieldsList = this.services.changesService.planningFieldsList;
                this._enableOrDisableFields(lockField.name, editable, planningFieldsList, modelSchema, true);
            } else if (lockField.maintenance_window) {
                let maintenanceWindowField = this.services.changesService.maintenanceWindowField;
                this._enableOrDisableFields(lockField.name, editable, maintenanceWindowField, modelSchema, true);
            } else {
                this._enableOrDisableFields(lockField.name, editable, formSchema.fields, modelSchema, false)
            }

            if (editable) {
                this._updateBrFieldState(modelSchema, lockField.name, 'editable', true);
            }
        });
    }

    _iterateFieldsToMandateForEditForm(formSchema, mandate, modelSchema) {
        this.fieldsToMandateByLifecycle.forEach(( {name} ) => {
            if (EDIT_FORM_LIFECYCLE_FIELDS[this.module]?.includes(name)) {
                name = PROPERTY_FORM_SCHEMA_EDIT_FORM_SCHEMA_MAPPING[this.module]?.[name] || name;
                this._mandateOrUnMandateFields(name, mandate, formSchema.fields, modelSchema, false)
            }
        });
    }

    _iterateFieldsToLockForEditForm(formSchema, editable, modelSchema) {
        this.fieldsToLockByLifecycle.forEach(( {name} ) => {
            if (EDIT_FORM_LIFECYCLE_FIELDS[this.module]?.includes(name)) {
                name = PROPERTY_FORM_SCHEMA_EDIT_FORM_SCHEMA_MAPPING[this.module]?.[name] || name;
                this._enableOrDisableFields(name, editable, formSchema.fields, modelSchema, false)
            }
        })
    }

    // nonFormSchemaField - planning fields , maintenance window field
    _mandateOrUnMandateFields(fieldName, mandate, formFields = [], modelSchema, nonFormSchemaField = false) {
        if (!formFields.length) {
            return;
        }

        let field = this._getFieldFromFormSchema(fieldName, formFields);
        if (!field) return;
        
        let fieldNameInSchema = nonFormSchemaField ? field.fieldNameForCLC : field.name;
        set(field, 'required', mandate);
        if (nonFormSchemaField) {
            set(field.fieldState, 'required', mandate); 
            this._updateBrFieldState(modelSchema, fieldNameInSchema, 'required', mandate);
        } 

        if (field.isNestedField) {
            this._updateNestedFieldsState(field, 'required', mandate);
        }

        // If BR/MKP has already disabled/hidden this field, it needs to be shown/enabled as CLC is making it mandatory
        if (mandate) {
            this._updateBrFieldState(modelSchema, fieldNameInSchema, 'hidden', false);
            this._updateBrFieldState(modelSchema, fieldNameInSchema, 'editable', true);

            if (nonFormSchemaField) {
                set(field.fieldState, 'hidden', false);
                set(field.fieldState, 'editable', true);

                set(field, 'hidden', false);
                set(field, 'editable', true);
            }

            if (!nonFormSchemaField) { 
                const isFieldHiddenFromMkP = this.services.marketplaceAdapter.interfaceFormProperties[this.page][`${field.name}-hidden`];
                isFieldHiddenFromMkP && set(field, 'hidden', false);

                const isFieldDisabledFromMkP = this.services.marketplaceAdapter.interfaceFormProperties[this.page][`${field.name}-editable`] === false;
                isFieldDisabledFromMkP && set(field, 'editable', true);
            }
        }
        if (nonFormSchemaField) {
            this.services.changesService.dynamicNFSFields?.setDynamicNFSFieldValue(field);
        }
    }
    
    // nonFormSchemaField - planning fields , maintenance window field
    _enableOrDisableFields(fieldName, editable, formFields = [], modelSchema, nonFormSchemaField = false) {
        if (!formFields.length) {
            return;
        }

        let field = this._getFieldFromFormSchema(fieldName, formFields);
        if (!field) return;

        let fieldNameInSchema = nonFormSchemaField ? field.fieldNameForCLC : field.name;
        set(field, 'editable', editable);
        if (nonFormSchemaField) {
            set(field.fieldState, 'editable', editable);
            this._updateBrFieldState(modelSchema, fieldNameInSchema, 'editable', editable);
        }

        if (field.isNestedField) {
            this._updateNestedFieldsState(field, 'editable', editable);
        }

        // If BR/MKP has already mandated this field, it needs to be un-mandated as CLC is locking(disabling) this field
        if (!editable) {
            this._updateBrFieldState(modelSchema, fieldNameInSchema, 'required', false);

            if (nonFormSchemaField) {
                set(field.fieldState, 'required', false);
                set(field, 'required', false);
            }
        }
        if (nonFormSchemaField) {
            this.services.changesService.dynamicNFSFields?.setDynamicNFSFieldValue(field);
        }
    }

    _updateNestedFieldsState(field, property, value) {
        let nestedField = field.fields[0];
        if (!nestedField) return;
        set(nestedField, property, value);
        this._updateNestedFieldsState(nestedField, property, value);
    }

    _updateBrFieldState(modelSchema, fieldName, property, value) {
        // `modelSchema.brExecutor` may not be present until BR flow is ready in the page
        modelSchema.brExecutor?.updateFieldState(fieldName, property, value);
    }

    _isMaintenanceWindow(fieldName) {
        return fieldName === MAINTENANCE_WINDOW_ID || fieldName === MAINTENANCE_WINDOW;
    }

    /**
     * Check if the action is allowed on the field based on the lifecycle conflict
     *
     * @param {string} fieldName - name of the field on which BR/MKP action will be performed
     * @param {string} action - hide/show/enable/disable/mandate/unmandate/populate/remove/setValue - possible actions via BR/MKP
     * @returns {object} - {
     * 	    allowAction: true/false,  ---> denotes if the intended action is permitted by CLC or not
     *      clcAction: ['editable', 'required']  --> conveys which state to re-set in  BR/Mkp context
     * }
     *
     * CLC operations :
     *  Case 1: Disabled(locked) by CLC :
     *      - Allowed actions: Hide, Show, Disable(same action), Non mandate
     *      - Restricted: Enable, Mandate, Set options, Remove options, setValue
     *  Case 2: Mandated by CLC :
     *      - Allowed actions: Mandate(same action), Show, Enable, (Set options, Remove option - as per legacy), SetValue
     *      - Restricted actions: Unmandate, Hide, Disable
     *
     * BR/Mkp Action names :
     *  - All actions = ['unmandate', 'mandate', 'hide', 'show', 'enable', 'disable', 'populate', 'remove', 'setValue']
     *  - Action restricted on CLC locked fields = ['enable', 'mandate', 'populate', 'remove', 'setValue']
     *  - Action restricted on CLC Mandated fields = ['unmandate', 'hide', 'disable']
     */
    checkLifeCycleConflict(fieldName, action) {
        fieldName = fieldName.includes('customFields.') ? fieldName : underscore(fieldName);

        const lockFieldNames = this.fieldsToLockByLifecycle.map(({ name }) => name);
        const mandatedFieldsName = this.fieldsToMandateByLifecycle.map(({ name }) => name);

        const hasDisableConflict = lockFieldNames.includes(fieldName);
        const hasMandateConflict = mandatedFieldsName.includes(fieldName);

        let allowAction = true;
        let clcActions = [];

        if (hasDisableConflict && !hasMandateConflict) {
            allowAction = !LC_LOCKED_FIELDS_RESTRICTED_ACTIONS.includes(action);
            clcActions = ['editable'];
        } else if(!hasDisableConflict && hasMandateConflict) {
            allowAction = !LC_MANDATED_FIELDS_RESTRICTED_ACTIONS.includes(action);
            clcActions = ['required'];
        } else if(hasDisableConflict && hasMandateConflict) {
            allowAction = !LC_LOCKED_FIELDS_RESTRICTED_ACTIONS.includes(action) && !LC_MANDATED_FIELDS_RESTRICTED_ACTIONS.includes(action)
            clcActions = ['editable', 'required'];
        }

        return { allowAction, clcActions };
    }

}
