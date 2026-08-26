import { camelize, underscore } from '@ember/string';
import { set } from '@ember/object';
import { run } from '@ember/runloop';
import { LOOKUP_DATA_SOURCE_MAP } from 'freshservice/constants/common/form-field-configs/default';
import { ENTITY_CLOSED_STATUSES } from 'freshservice/constants/module-form';
import TimeUtil from 'freshservice/utils/time-util';

/**
 * @description 
 * This method sets the field tooltips and highlights for the fields that have been updated by the auto-refresh feature.
 */
const updateAutoRefreshFields = (schemaFields, fieldTooltips, autoRefreshUpdatedFields, updatedCustomProperties, intl, config) => {
    clearAutoRefreshFields(schemaFields);
    const autoRefreshUpdatedFieldNames = Object.keys(autoRefreshUpdatedFields);
    if (autoRefreshUpdatedFieldNames.length) {
        const fieldsFlattened = flattenFields(schemaFields);
        fieldsFlattened.forEach((field) => {
            const fieldName = field.disableCamelize ? field.name : camelize(field.name);
            if (autoRefreshUpdatedFieldNames.includes(fieldName)) {
                const updatedField = autoRefreshUpdatedFields[fieldName];
                if (!updatedField.hasConflict) {
                    fieldTooltips.push({
                        tooltipText: intl.t('fs.tcpr_common.details.auto_refresh.field_tooltip', { user: updatedField.updatedBy }),
                        wormholeSelector: `.${config.module}-property-form [formserv-field-name="${fieldName}"]`,
                    });
                    if (!field.defaultField) {
                        // Remove from `updatedCustomProperties` the updated custom fields without any conflict
                        const customFieldName = fieldName.replace('customFields.', '');
                        delete updatedCustomProperties[customFieldName];
                    }
                }
                if (!updatedField.notLatest) {
                    run.next(() => set(field, 'highlightField', true));
                }
                set(field, 'showNudge', true); // To show the orange circle (nudge) on the top right of field input
            }
        });
    }
};

const clearAutoRefreshFields = (schemaFields) => {
    const fieldsFlattened = flattenFields(schemaFields);
    fieldsFlattened.forEach((field) => {
        if (field.showNudge) {
            set(field, 'showNudge', false);
            set(field, 'highlightField', false);
            set(field, 'fieldConflict', null);
        }
    });
};

/**
 * @description 
 * This method triggers marketplace event for the fields that have been updated by the auto-refresh feature.
 * Currently used for "propertyChanged" event.
 */
const triggerMarketplaceEvent = (schemaFields, autoRefreshUpdatedFields, publishMarketplaceEvent) => {
    const autoRefreshUpdatedFieldNames = Object.keys(autoRefreshUpdatedFields);
    if (autoRefreshUpdatedFieldNames.length) {
        const fieldsFlattened = flattenFields(schemaFields);
        fieldsFlattened.forEach((field) => {
            const fieldName = field.disableCamelize ? field.name : camelize(field.name);
            if (autoRefreshUpdatedFieldNames.includes(fieldName)) {
                const updatedField = autoRefreshUpdatedFields[fieldName];

                if (!updatedField.hasConflict && !updatedField.notLatest) {
                    publishMarketplaceEvent(fieldName, updatedField.previousValueInModel, updatedField.value);
                }
            }
        });
    }
};

/**
 * @description 
 * This method sets required data to show conflict message and actions for the fields that have been updated by the auto-refresh feature.
 */
const setConflictInForm = (schemaFields, autoRefreshUpdatedFields, intl) => {
    const autoRefreshConflictFieldsNames = Object.entries(autoRefreshUpdatedFields)
        .filter(entry => entry[1].hasConflict)
        .map(entry => entry[0]);
    if (autoRefreshConflictFieldsNames.length) {
        const fieldsFlattened = flattenFields(schemaFields);
        fieldsFlattened.forEach((field) => {
            const fieldName = field.disableCamelize ? field.name : camelize(field.name);
            if (autoRefreshConflictFieldsNames.includes(fieldName)) {
                let updatedField = autoRefreshUpdatedFields[fieldName], from, to;
                if (updatedField.fromValue || updatedField.toValue) {
                    from = updatedField.fromValue ?? intl.t('fs.common.none');
                    to = updatedField.toValue ?? intl.t('fs.common.none');
                }
                const message = _getConflictMessage(updatedField, intl, from, to),
                    actions = _getConflictActions(updatedField);
                const fieldConflict = {
                    text: `${message}${actions.length > 1 ? '<br>' : ''}`,
                    actions
                };
                set(field, 'fieldConflict', fieldConflict);
                toggleAriaDescription(true, fieldName, message?.replace(/<\/?b>/g, ''));
            }
        });
    }
};

/**
 * @description 
 * Special handling of store payload for few fields
 */
const handleSpecialDefaultFields = (moduleName, field, storePayload, rtsPayload, isDeptSearchEnabled, store) => {
    const payloadExtra = (typeof rtsPayload.extra === 'string')
        ? JSON.parse(rtsPayload.extra)
        : rtsPayload.extra;
    const modelChanges = (typeof payloadExtra.model_changes === 'string')
        ? JSON.parse(payloadExtra.model_changes)
        : payloadExtra.model_changes;
    const modelProperties = (typeof payloadExtra.model_properties === 'string')
        ? JSON.parse(payloadExtra.model_properties)
        : payloadExtra.model_properties;

    handleAgentInModelChanges(modelChanges);

	switch (field) {
        case 'status':
            var currentStats = store.peekRecord(moduleName, storePayload.id)['stats'];
            var updatedStats = {
                status_updated_at: payloadExtra.status_updated_at || null,
                stopped_since: payloadExtra.sla_timer_stopped_at || null,
                resolved_at: payloadExtra.resolved_at || null,
                closed_at: payloadExtra.closed_at || null
            };
            storePayload['summary_status'] = {
                id: modelChanges.status[1],
                name: modelChanges.status_name[1]
            }
            storePayload['stats'] = { ...currentStats, ...updatedStats };
            if (payloadExtra.resolution_time_taken?.length) {
                storePayload['resolution_time_taken'] = payloadExtra.resolution_time_taken;
            }
            if (moduleName === 'change'
                && storePayload['status'] === ENTITY_CLOSED_STATUSES.change.closed
                && modelProperties.approval_status) {
                storePayload['approval_status'] = modelProperties.approval_status.id;
            }
            break;
        case 'department_id':
            if (isDeptSearchEnabled) {
                storePayload['department'] = {
                    id: modelChanges.department_id[1],
                    name: modelChanges.department_name[1]
                }
            }
            break;
        case 'tags':
            var tags = modelChanges.ticket_tags[1];
            storePayload['tags'] = tags.map(tag => ({ name: tag }));
            break;
        case 'planned_effort':
            if (storePayload['planned_effort'] === "none") {
                storePayload['planned_effort'] = null;
            }
            break;
        case 'responder_id':
            if (moduleName === 'change') {
                storePayload['agent_id'] = modelChanges.responder_id[1];
            }
            break;
        case 'approval_status':
            if (moduleName === 'change') {
                storePayload['approval_status'] = modelChanges.approval_status[1].id;
            }
            break;
        default:
            // default case if needed
            break;
    }
};

/**
 * @description 
 * Special handling for agent field as the attr name differs within TPCR
 */
const handleAgentInModelChanges = (modelChanges) => {
    if(modelChanges?.owner_id && !modelChanges?.responder_id) {
        modelChanges.responder_id = modelChanges.owner_id;
    }
};

/**
 * @description 
 * Sets conflict data in updatedFields in advanced-auto-refresh service
 */
const setConflictInUpdatedFields = ({ model, changedCustomFields, fieldConfigs, fieldsUpdated, storePayload, groupsAndAgents, dateService }) => {
    // Getting the names of default/custom fields with unsaved changes (draft) that are present in fieldsUpdated
    const allChangedAttributes = _fetchChangedAttributes(model, changedCustomFields, fieldConfigs);
    const conflictFieldNames = Object.keys(allChangedAttributes).filter(attribute => attribute in fieldsUpdated);
    const childFieldMap = getChildFieldMap(fieldConfigs);
    const childrenFieldsHavingConflict = [];

    Object.entries(fieldsUpdated).forEach(([field, value]) => {
        if (conflictFieldNames.includes(field)) {
            const isCustomField = field.startsWith('customFields.');
            let fieldName, draftValue, updatedValue;

            if (isCustomField) {
                fieldName = field.replace('customFields.', '');
                draftValue = model.customFields[fieldName]?.id || model.customFields[fieldName];
                updatedValue = storePayload.custom_fields[fieldName]?.id || storePayload.custom_fields[fieldName];
            } else {
                fieldName = underscore(field);
                draftValue = model[field];
                updatedValue = storePayload[fieldName];
            }

            if (compareDraftUpdateValues(draftValue, updatedValue, value?.fieldConfig)) {
                setFieldConflictValues(value, childFieldMap, childrenFieldsHavingConflict, groupsAndAgents, dateService);
                // For default fields, we just need to simply remove the conflicted field from storePayload to prevent it from being updated in AAR flow.
                // For custom fields, we need to update the conflicted field in storePayload.custom_fields with its draft value to prevent it from being updated in AAR flow.
                if (isCustomField) {
                    storePayload.custom_fields[fieldName] = model.customFields[fieldName];
                } else {
                    delete storePayload[fieldName];
                }
            }
        }
    });

    /** nested field related handling */

    // child level conflicts are also shown in parent field
    childrenFieldsHavingConflict.forEach((child) => {
        _setConflictInParentField(child, childFieldMap, fieldsUpdated, storePayload);
    });

    // when parent nested field has conflict - value of other levels below it should not get synced on AAR
    for (let field in fieldsUpdated) {
        if (fieldsUpdated[field].hasConflict && _isNestedParent(fieldsUpdated[field].fieldConfig)) {
            _removeChildFieldsFromFieldsUpdated(field, fieldsUpdated, fieldConfigs, storePayload);
        }
    }

    /** nested field related handling ends */

    _removeRelatedFieldsOnConflict(storePayload);
};

/**
 * @description 
 * Fetches changed attributes in the form to show conflict
 */
const _fetchChangedAttributes = (model, changedCustomFields, fieldConfigs) => {
    const changedDefaultAttributes = model.changedAttributes();
    const changedCustomAttributes = Object.fromEntries(Object.entries(changedCustomFields).map(([key, value]) => [`customFields.${key}`, value]));
    let changedCustomNestedChildren = {};

    // if a level one custom nested field gets changed, assume that the lower levels also got changed
    for(let field in changedCustomAttributes){
        let nestedChildren = findChildrenFields(field, fieldConfigs);

        if(nestedChildren.length){
            let nestedChildrenObj = Object.fromEntries(nestedChildren.map(field => [_fetchFieldName({field}), null]));
            changedCustomNestedChildren = { ...changedCustomNestedChildren, ...nestedChildrenObj};
        }
    }

    const allChangedAttributes = { ...changedDefaultAttributes, ...changedCustomAttributes, ...changedCustomNestedChildren };

    // for change and problem agentId in model is mapped to responderId in form
    if(allChangedAttributes.agentId) {
        allChangedAttributes.responderId = allChangedAttributes.agentId;
    }

    return allChangedAttributes;
}

/**
 * @description 
 * [nested-field-handling]: removes child level fields from fieldsUpdated and storePayload on conflict in parent field
 */
const _removeChildFieldsFromFieldsUpdated = (field, fieldsUpdated, fieldConfigs, storePayload) => {
    const childrenFields = findChildrenFields(field, fieldConfigs);

    childrenFields.forEach((child) => {
        let childFieldName = _fetchFieldName({field:child, forStore: false});

        _removeFieldFromStorePayload(child, storePayload);
        delete fieldsUpdated[childFieldName];
    });
};

const _removeRelatedFieldsOnConflict = (storePayload) => {
    if (!storePayload.status) {
        // If 'status' is not present in store payload, we can remove these also from the storePayload.
        // This will prevent the status name in the summary card from getting updated before applying conflict in the status field.
        delete storePayload.status_name;
        delete storePayload.summary_status;
    }
};

/**
 * @description 
 * [nested-field-handling]: child level conflicts are also shown in parent field
 */
const _setConflictInParentField = (child, childFieldMap, fieldsUpdated, storePayload) => {
    let parentFieldName = childFieldMap[child];
    let childFieldName = _fetchFieldName({field:child, forStore: false});
    let parentFieldNameUpdated = _fetchFieldName({field:parentFieldName, forStore: false});

    // setting type manually to avoid an iteration of form fields
    let parentFieldType = parentFieldNameUpdated === 'category' ? 'default_category' : 'nested_field';
    const fieldInfo = fieldsUpdated[childFieldName];
    // Add parent to fieldsUpdated with conflict
    fieldsUpdated[parentFieldNameUpdated] = { updatedBy: fieldInfo.updatedBy, hasConflict: true, notLatest: true, fieldConfig: { fieldType: parentFieldType }};
    // Remove child from fieldsUpdated
    _removeFieldFromStorePayload(parentFieldName, storePayload);
    delete fieldsUpdated[childFieldName];
};

/**
 * @description 
 * Removes field from store payload
 */
const _removeFieldFromStorePayload = (field, storePayload) => {
    let storePayloadFieldName = _fetchFieldName({field, forStore: true});
    let isCustomField = field.startsWith('cf_');

    if (isCustomField) {
        delete storePayload.custom_fields[storePayloadFieldName];
    } else {
        delete storePayload[storePayloadFieldName];
    }
}

/**
 * @description 
 * fetches field name for store or updatedFields from fieldConfig
 */
const _fetchFieldName = ({field, forStore}) => {
    if (forStore) {
        return field.startsWith('cf_') ? field.replace('cf_', '') : underscore(field);
    } else {
        return field.startsWith('cf_') ? field.replace('cf_', 'customFields.') : camelize(field);
    }
};

/**
 * @description 
 * Rollback a single attribute
 */
const rollbackAttribute = (model, property) => {
    const attributeChange = model.changedAttributes()[property];

    if (attributeChange) {
        model.set(property, attributeChange[0]);
    }
}

/**
 * @description 
 * Special handling of store payload for custom fields 
 * @param fetchPrevious true - returns previous value, false - returns current/new value
 */ 
const handleCustomFields = async (customFields, fieldConfigs, fetchEntityFromDB, fetchPrevious) => {
    const valueIndex = fetchPrevious ? 0 : 1;
    let updatedCustomFields = {};
    let textualFieldNames = [];

    customFields.forEach(field => {
        let fieldConfig = fieldConfigs.find(fieldConfig => +fieldConfig.id === field.id);
        let fieldName = fieldConfig?.name?.replace('cf_', '');

        if(fieldName) {
            if(_isParaField(fieldConfig) || _isTextField(fieldConfig)) {
                // para and text fields values are not send through RTS payload due to their size
                textualFieldNames.push(fieldName);
            } else if(field.nullified && !fetchPrevious) {
                updatedCustomFields[fieldName] = _isMultiLookupField(fieldConfig) ? undefined : null;
            } else if(_isCheckboxField(fieldConfig)) {
                // uncheck of checkbox fields sets isEmpty to true, 
                // hence assuming checkbox field is checked if this condition is entered
                updatedCustomFields[fieldName] = true;
            } else if(_isLookupField(fieldConfig)) {
                updatedCustomFields[fieldName] = field.value_hash[valueIndex];
            } else {
                updatedCustomFields[fieldName] = field.value[valueIndex];
            }
        }
    });

    if(textualFieldNames.length && !fetchPrevious) {
        let textualFields = await _handleTextualFields(textualFieldNames, fetchEntityFromDB);
        updatedCustomFields = {...updatedCustomFields, ...textualFields};
    }

    return updatedCustomFields;
}

/**
 * @description 
 * textual field values are fetched through API call as they are not sent in RTS payload
 */ 
const _handleTextualFields = async (textualFieldNames, fetchEntityFromDB) => {
    let modelData = await fetchEntityFromDB();
    let textualFields = {};

    textualFieldNames.forEach(fieldName => {
        textualFields[fieldName] = modelData.custom_fields?.[fieldName];
    });

    return textualFields;
}

/**
 * @description 
 * Special handling of updatedFields map for custom fields 
 */ 
const fetchUpdatedCustomFieldMap = (customFields, fieldConfigs, model, actor, storePayload, previousState) => {
    let updatedCustomFields = {};

    customFields.forEach(field => {
        let fieldConfig = fieldConfigs.find(fieldConfig => +fieldConfig.id === field.id);
        let fieldName = fieldConfig?.name?.replace('cf_', '');

        if(fieldName) {
            updatedCustomFields[fieldName] = {
                fieldConfig,
                previousValueInModel: model.get(`customFields.${fieldName}`),
                previousValue: previousState['custom_fields'][fieldName], // Previous value in RTS payload
                value: storePayload['custom_fields'][fieldName],
                updatedBy: actor
            };
        }
    });

    return updatedCustomFields;
}

/**
 * @description 
 * sets hasConflict and from/to values in updatedFields for fields having conflict
 */ 
const setFieldConflictValues = (fieldUpdated, childFieldMap, childrenFieldsHavingConflict, groupsAndAgents, dateService) => {
    if (childFieldMap[fieldUpdated.fieldConfig?.name]) {
        // No need to set conflict if is a nested child field. We will set it for the parent.
        childrenFieldsHavingConflict.push(fieldUpdated.fieldConfig.name);
        return;
    }
    fieldUpdated.hasConflict = true;
    fieldUpdated.notLatest = true;

    // Setting "from" and "to" values in conflict message
    const config = fieldUpdated.fieldConfig;
    const fieldTypesToIgnore = ['custom_paragraph', 'custom_text', 'custom_multi_lookup', 'custom_multi_select_dropdown'];
    if (fieldTypesToIgnore.includes(config?.fieldType) || !config) {
        return;
    }

    if (_isLookupField(config)) {
        // Custom: lookup fields
        fieldUpdated.fromValue = fieldUpdated.previousValue?.name || fieldUpdated.previousValue?.value;
        fieldUpdated.toValue = fieldUpdated.value?.name || fieldUpdated.value?.value;
    } else if (_isDateField(config)) {
        fieldUpdated.fromValue = _getDateFormatted(dateService, fieldUpdated.previousValue, config.dateOnly);
        fieldUpdated.toValue = _getDateFormatted(dateService, fieldUpdated.value, config.dateOnly);
    } else if (!config.defaultField) {
        // Other custom fields
        fieldUpdated.fromValue = fieldUpdated.previousValue;
        fieldUpdated.toValue = fieldUpdated.value;
    } else if (config.fieldType === 'default_group' || config.fieldType === 'default_agent') {
        const choices = config.fieldType === 'default_group' ? groupsAndAgents.groups : groupsAndAgents.agents;
        fieldUpdated.fromValue = choices.find(c => c.id == fieldUpdated.previousValue)?.displayName;
        fieldUpdated.toValue = choices.find(c => c.id == fieldUpdated.value)?.displayName;
    } else if (config.choices) {
        // Default dropdown fields
        fieldUpdated.fromValue = config.choices.find(c => c.id === fieldUpdated.previousValue)?.value;
        fieldUpdated.toValue = config.choices.find(c => c.id === fieldUpdated.value)?.value;
    }
}

const _getConflictMessage = (updatedField, intl, from, to) => {
    if (from && to) {
        return intl.t('fs.tcpr_common.details.auto_refresh.conflict_message', { user: updatedField.updatedBy, from, to });
    } else if (updatedField.fieldConfig && _isParaField(updatedField.fieldConfig) && !updatedField.value) {
        return intl.t('fs.tcpr_common.details.auto_refresh.conflict_message_empty', { user: updatedField.updatedBy });
    } else {
        return intl.t('fs.tcpr_common.details.auto_refresh.field_tooltip', { user: updatedField.updatedBy });
    }
}

const _getConflictActions = (updatedField) => {
    if (updatedField.fieldConfig && _isParaField(updatedField.fieldConfig) && updatedField.value) {
        return [
            { label: 'fs.common.preview', value: 'preview' },
            { label: 'fs.tcpr_common.details.auto_refresh.insert', value: 'insert' },
            { label: 'fs.tcpr_common.details.auto_refresh.replace', value: 'apply' }
        ];
    } else {
        return [{ label: 'fs.common.apply', value: 'apply' }];
    }
}

/**
 * @description 
 * Compares draft and updated values for a field, to avoid conflict in case of same values
 */ 
const compareDraftUpdateValues = (draft, updated, fieldConfig) => {
    if (fieldConfig && draft && updated) {
        if (_isDateField(fieldConfig)) {
            if (fieldConfig.dateOnly) {
                return new Date(draft).toDateString() !== new Date(updated).toDateString();
            }
            return new Date(draft).getTime() !== new Date(updated).getTime();
        } else if (fieldConfig.fieldType === 'custom_multi_lookup' ||
            (fieldConfig.fieldType === 'custom_multi_select_dropdown' && fieldConfig.lookupConfig?.data_source && LOOKUP_DATA_SOURCE_MAP[fieldConfig.lookupConfig.data_source] === 'locations')) {
            draft = draft.map((item) => item.id);
            updated = updated.map((item) => item.id);
            return !(arraysAreEqual(draft, updated));
        } else if (fieldConfig.fieldType === 'custom_multi_select_dropdown') {
            return !(arraysAreEqual(draft, updated));
        } else if (fieldConfig.fieldType === 'default_tags') {
            draft = draft.map((item) => item.value);
            updated = updated.map((item) => item.name);
            return !(arraysAreEqual(draft, updated));
        }
    }
    return (draft != updated);
}

const focusField = (fieldName) => {
    const inputSelectorToFocus = [
        '[tabindex="0"]',
        'input',
        'textarea'
    ];

    let fieldWrapper = document.querySelector(`[data-test-field-name="${fieldName}"]`);
    let fieldToFocus = fieldWrapper?.querySelector(inputSelectorToFocus.join(','));

    fieldToFocus?.focus();
}

const arraysAreEqual = (arr1, arr2) => {
    return Array.isArray(arr1) && Array.isArray(arr2) &&
        arr1.length === arr2.length && arr1.every(item => arr2.includes(item));
}

const _getDateFormatted = (dateService, value, isDateOnly) => {
    if (!value || value === 'none') {
        // retuning null so that properly translated "None" is displayed in conflict message.
        return null;
    } else if (isDateOnly) {
        return TimeUtil.formatDateOnly(value, dateService.dateTimeFormats.getFormat['dateWithoutDay'], dateService.moment);
    }
    return TimeUtil.formatDate(value, dateService.dateTimeFormats.getFormat['dateTimeAtWithoutDayFormattedAt'], dateService.moment);
}

const getParentFieldMap = (fieldConfigs) => {
    const parentMap = {};
    for (const field of fieldConfigs) {
        if (field?.nestedFields?.length > 0) {
            parentMap[field.name] = field.nestedFields.map(child => child.name);
        }
    }
    return parentMap;
}

const getChildFieldMap = (fieldConfigs) => {
    const childMap = {};
    for (const field of fieldConfigs) {
        if (field?.nestedFields) {
            const parentName = field.name;
            for (const child of field.nestedFields) {
                childMap[child.name] = parentName;
            }
        }
    }
    return childMap;
}

const findChildrenFields = (fieldName, fieldConfigs) => {
    const parentFieldMap = getParentFieldMap(fieldConfigs);
    const fieldNameInMap = fieldName.replace('customFields.', 'cf_');
    if (parentFieldMap[fieldNameInMap]) {
        return parentFieldMap[fieldNameInMap];
    }
    return [];
}

const flattenNestedFields = (fieldConfigs) => {
    let nestedFields = [];

    fieldConfigs.forEach(fieldConfig => {
        if(fieldConfig.nestedFields) {
            nestedFields = [...nestedFields, ...fieldConfig.nestedFields];
        }
    })

    return [...fieldConfigs, ...nestedFields];
}

const flattenFields = (fieldConfigs) =>
    fieldConfigs.flatMap(config =>
        config.fields ? [config, ...flattenFields(config.fields)] : [config]);

const toggleAriaDescribedBy = (toggle, tooltipTarget) => {
    let fieldWrapper = tooltipTarget?.closest('[field-updated]');
    let targetElement = fieldWrapper?.querySelector('input, textarea') || fieldWrapper?.querySelector('.ember-power-select-trigger');
    let tooltipElement = fieldWrapper?.querySelector('.ember-tooltip');

    if (targetElement && tooltipElement) {
        toggle ? targetElement.setAttribute('aria-describedby', tooltipElement.id) : targetElement.removeAttribute('aria-describedby');
    }
}

const toggleAriaDescription = (toggle, fieldName, message) => {
    let fieldWrapper = document.querySelector(`[formserv-field-name="${fieldName}"]`);
    let targetElement = fieldWrapper?.querySelector('input, textarea') || fieldWrapper?.querySelector('.ember-power-select-trigger');

    if (targetElement) {
        if(toggle) {
            targetElement.removeAttribute('aria-describedby')
            targetElement.setAttribute('aria-description', message)
        } else {
            targetElement.removeAttribute('aria-description');
        }
    }
}

const _isLookupField = (fieldConfig) => {
    return (fieldConfig.lookupConfig?.data_source && LOOKUP_DATA_SOURCE_MAP[fieldConfig.lookupConfig.data_source] === 'locations')
        || fieldConfig.fieldType === 'custom_lookup'
        || fieldConfig.fieldType === 'custom_multi_lookup';
}

const _isMultiLookupField = (fieldConfig) => {
    return (fieldConfig.lookupConfig?.data_source 
            && LOOKUP_DATA_SOURCE_MAP[fieldConfig.lookupConfig.data_source] === 'locations'
            && fieldConfig.fieldType === 'custom_multi_select_dropdown')
        || fieldConfig.fieldType === 'custom_multi_lookup';
}

const _isDateField = (fieldConfig) => {
    return fieldConfig.fieldType === 'default_planned_start_date' || fieldConfig.fieldType === 'default_planned_end_date' || fieldConfig.fieldType === 'custom_date';
}

const _isParaField = (fieldConfig) => {
    return fieldConfig.fieldType === 'custom_paragraph';
}

const _isTextField = (fieldConfig) => {
    return fieldConfig.fieldType === 'custom_text';
}

const _isCheckboxField = (fieldConfig) => {
    return fieldConfig.fieldType === 'custom_checkbox';
}

const _isNestedParent = (fieldConfig) => {
    return fieldConfig?.fieldType === 'default_category' || fieldConfig?.fieldType === 'nested_field';
}

export {
    flattenNestedFields,
    flattenFields,
    handleCustomFields,
    handleSpecialDefaultFields,
    setConflictInUpdatedFields,
    fetchUpdatedCustomFieldMap,
    updateAutoRefreshFields,
    rollbackAttribute,
    setConflictInForm,
    findChildrenFields,
    triggerMarketplaceEvent,
    handleAgentInModelChanges,
    compareDraftUpdateValues,
    focusField,
    toggleAriaDescribedBy,
    toggleAriaDescription
}