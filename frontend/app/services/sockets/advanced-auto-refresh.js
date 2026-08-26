import Service, { inject as service } from '@ember/service';
import { tracked, cached } from '@glimmer/tracking';
import { underscore, camelize } from '@ember/string';
import { later, cancel, next } from '@ember/runloop';
import { action } from '@ember/object';
import { pluralize } from 'ember-inflector';
import { getOwner } from '@ember/application';
import { deepCloneNestedObject, conditionalLogger, trackInAnalytics } from 'freshservice/utils/common';

// utils
import {
    flattenNestedFields, 
    handleCustomFields,
    handleSpecialDefaultFields,
    setConflictInUpdatedFields,
    fetchUpdatedCustomFieldMap,
    rollbackAttribute,
    handleAgentInModelChanges,
    findChildrenFields,
    toggleAriaDescribedBy,
    toggleAriaDescription,
    focusField
} from 'freshservice/utils/tcpr/advanced-auto-refresh';

const FIELD_NAME_ALIAS = {
	group: 'group_id',
	agent: 'responder_id',
	requester: 'requester_id',
	requesterId: 'requester_id',
	department: 'department_id'
};
const AAR_REDIRECT_MSG_PROPS = {
	timeout     : 6000,
	priority    : 100,
	sticky      : false,
	showProgress: true
};
const FREQUENT_UPDATE_THRESHOLD = 3;

export default class AdvancedAutoRefreshService extends Service {
    // instance properties
    moduleService = null;
    changedCustomFields = {};
    terminatedFlashMessage = null;
    fieldsUpdatedCache = {};
    storePayloadCache = {};
    timerInterval = null;
    updateLater = null;
    currentEntityCustomFields = {};
    previousUpdateJustApplied = false;
    numberOfFrequentUpdates = 0;
    frequentUpdateLater = null;

    // tracked properties
    @tracked fieldsUpdated = {}
    @tracked lastUpdate = {}
    @tracked context = {};
    @tracked terminated = false;
    @tracked storeChangesYetToPush = false;
    @tracked timer;
    @tracked disablePropertySubmit = false;

    // services
    @service intl;
    @service store;
    @service fetch;
    @service router;
    @service moment;
    @service announcer;
    @service dateTimeFormats;
    @service currentUser;
    @service flashMessages;
    @service currentAccount;
    @service('module-fields') moduleFieldsService;

    // getters
    get isDeptSearchEnabled() {
        return this.currentAccount.hasFeature('department_search');
    }

    @cached
    get model() {
        return this.store.peekRecord(this.module, this.context.id);
    }

    get options() {
        return this.context.options;
    }

    get module() {
        return this.context.module;
    }

    get modulePlural() {
        return pluralize(this.module);
    }

    get fieldConfigs() {
        let fieldConfigs =  this.moduleFieldsService[`${this.module}FormFields`] || [];
        return flattenNestedFields(fieldConfigs);
    }

    // public methods

    setChangedCustomFields(changedCustomFields) {
        this.changedCustomFields = changedCustomFields;
    }

    resetChangedCustomFields() {
        this.changedCustomFields = {};
    }

    setCurrentEntityCustomFields(customFields) {
        this.currentEntityCustomFields = {...customFields};
    }

    resetCurrentEntityCustomFields() {
        this.currentEntityCustomFields = {};
    }  
    
    setContext(context) {
        this.context = context;

            window.removeEventListener('message', this._onPostEvent);
            window.removeEventListener('focus', this._onFocusListener);
            window.addEventListener('message', this._onPostEvent);
            window.addEventListener('focus', this._onFocusListener);
    }

    resetContext() {
        this.context = {};
        this.resetChangedCustomFields();
        this.resetCurrentEntityCustomFields();
    }


    removeFieldFromUpdated(fieldName) {
        const fieldsUpdated = { ...this.fieldsUpdated };
        delete fieldsUpdated[fieldName];
        this.fieldsUpdated = fieldsUpdated;

        toggleAriaDescribedBy(false, document.querySelector(`[formserv-field-name="${fieldName}"]`));
        toggleAriaDescription(false, fieldName);
    }
    
    /**
     * @description 
     * first method that gets invoked on receiving the rts update
     */ 
    async triggerNotification(rtsPayload) {
        let storePayload = await this._fetchStorePayload(rtsPayload, false); // store payload = {id:1, status: 3}
        let previousState = await this._fetchStorePayload(rtsPayload, true);
        let fieldsUpdated = this._fetchUpdatedFieldMap(rtsPayload, storePayload, previousState); // fieldsUpdated = {status: {value:3, updatedBy:"Agent1"}}
        let updatedStopAttr = this.options.stopAttrs.find(key => Object.prototype.hasOwnProperty.call(storePayload, key));
        let updatedAccessControlAttrs = this.options.accessControlAttrs.filter(key => Object.prototype.hasOwnProperty.call(storePayload, key));

        if(updatedAccessControlAttrs.length) {
            this._checkAccess(storePayload, updatedAccessControlAttrs);
        }
        
        if(updatedStopAttr && storePayload[updatedStopAttr] && !this.terminated) {
            this._terminate(true);
            this._throwTerminateWarning(updatedStopAttr);
        }

        conditionalLogger.group('[AAR]: individual update event data');
        conditionalLogger.log('RTS payload: ', this._fetchModelChanges(rtsPayload));
        conditionalLogger.log('form field config formed: ', fieldsUpdated);
        conditionalLogger.log('store payload generated: ', storePayload);
        conditionalLogger.groupEnd();

        if(!this.terminated) {
            this.fieldsUpdatedCache = {...this.fieldsUpdatedCache, ...fieldsUpdated};

            if(storePayload.custom_fields) {
                storePayload.custom_fields = {...this.storePayloadCache.custom_fields, ...storePayload.custom_fields}
            }
            this.storePayloadCache = {...this.storePayloadCache, ...storePayload};
    
            // combine updates for a particular time (delay) and update in page at once
            if(!this.storeChangesYetToPush && Object.keys(this.fieldsUpdatedCache).length) {
                this._triggerTimer();
                this.updateLater = later(() => {
                    if (!document.hidden) {
                        this._restrictFrequentUpdates();
                        this._pushChangesToStore();
                    }
                }, this.options.delay);
                this.storeChangesYetToPush = true;
            }
        }
        
    }

    /**
     * @description 
     * triggered when user accepts the incoming change on conflict.
     */ 
    async applyIncomingChange(fieldName, action, publishMarketplaceEvent) {
        const childrenFields = findChildrenFields(fieldName, this.fieldConfigs);
        if (childrenFields.length) {
            // If "Apply" is triggered for a parent field, fetch from DB for both parent and children and apply for all of them.
            let fetchEntityFromDB = this._generateFetchEntityRequest();
            let modelData = await fetchEntityFromDB();

            // Apply for field (parent)
            let valueInModelData = fieldName.startsWith('customFields.') ?
                modelData.custom_fields[fieldName.replace('customFields.', '')] : modelData[underscore(fieldName)];
            this._applyIncomingChangeOnField(fieldName, valueInModelData, action, publishMarketplaceEvent);

            // Apply for its dependent fields
            childrenFields.forEach((child) => {
                let childFieldName = child.startsWith('cf_') ? child.replace('cf_', 'customFields.') : camelize(child);
                let childValueInModelData = child.startsWith('cf_') ?
                    modelData.custom_fields[child.replace('cf_', '')] : modelData[child];
                this._applyIncomingChangeOnField(childFieldName, childValueInModelData, action, publishMarketplaceEvent);
            });
        } else {
            const incomingValue = this.fieldsUpdated[fieldName].value;
            if (action === 'preview') {
                // This will be shown in the preview
                return incomingValue;
            }
            this._applyIncomingChangeOnField(fieldName, incomingValue, action, publishMarketplaceEvent);
        }

        // No need to show any preview
        return false;
    }

    /**
     * @description 
     * Fetch current entity - without draft changes
     */ 
    getCurrentEntity() {
        let currentEntity = deepCloneNestedObject(this.model);
        let changedDefaultFields = this.model.changedAttributes();

        // discard default field draft changes
        for (let key in changedDefaultFields) {
            currentEntity[key] = changedDefaultFields[key][0];
        }

        // discard custom field draft changes
        for (let key in this.changedCustomFields) {
            currentEntity.customFields[key] = this.currentEntityCustomFields[key];
        }

        return currentEntity;
    }

    /**
     * @description 
     * Reset AAR data on moving out of current entity (eg: ticket or change) details page
     */ 
    resetUpdates(onSubmit = false) {
        this.resetChangedCustomFields();

        // fieldsUpdated is listened by property-form component to update the fieldSchema, hence reset it only when needed
        if(Object.keys(this.fieldsUpdated).length) {
            Object.keys(this.fieldsUpdated).forEach(field => {
                toggleAriaDescription(false, field);
            });
            this.fieldsUpdated = {};
        }

        this._emptyCaches();

        if(onSubmit && this.context?.id) {
            this.setCurrentEntityCustomFields(this.model?.customFields);
        } else {
            this.terminated = false;
            this.disablePropertySubmit = false;
            this.resetCurrentEntityCustomFields();
        }
    }

    // private methods

    /**
     * @description 
     * updates store, removes field from updated fields and publishes marketplace event
     */ 
    _applyIncomingChangeOnField(fieldName, incomingValue, action, publishMarketplaceEvent) {
        const oldValue = this.model.get(fieldName);
        let storePayload = { id: this.context.id };
        let storePayloadFieldName = fieldName === 'responderId' && this.module !== 'ticket'
            ? 'agentId'
            : fieldName;
        // This will remove the field from model.changedAttributes() and disable the 'Update' button again.
        rollbackAttribute(this.model, storePayloadFieldName);

        if (fieldName.startsWith('customFields.')) {
            const customFieldName = fieldName.replace('customFields.', '');
            const currentCustomFields = this.model.customFields;
            if (action === 'insert') {
                // Insert is only for paragraph fields (textarea). Incoming is inserted in next line.
                const previousValue = currentCustomFields[customFieldName];
                incomingValue = (previousValue ? (previousValue + '\n') : '') + (incomingValue ?? '');
            }
            storePayload['custom_fields'] = { ...currentCustomFields, [customFieldName]: incomingValue };
        } else {
            storePayload[underscore(storePayloadFieldName)] = incomingValue;
        }

        this._applyIncomingChangeOnRelatedFields(fieldName, storePayload);

        this.store.pushPayload({ [this.module]: storePayload });

        this.removeFieldFromUpdated(fieldName);

        publishMarketplaceEvent(fieldName, oldValue, incomingValue);

        focusField(fieldName);
    }

    /**
     * @description 
     * On a second AAR event post 3s, previous updates are set as notLatest
     */ 
    _setNotLatest(fieldsUpdated) {
        for (let key in fieldsUpdated) {
            fieldsUpdated[key].notLatest = true;
        }
    }

    _applyIncomingChangeOnRelatedFields(fieldName, storePayload) {
        if (fieldName === 'status') {
            storePayload.status_name = this.fieldsUpdated.statusName?.value;
            storePayload.summary_status = {
                id: this.fieldsUpdated.status?.value,
                name: this.fieldsUpdated.statusName?.value
            };
        }
    }

    /**
     * @description 
     * Checks if entity access is lost on AAR event
     */ 
    _checkAccess(storePayload, updatedAccessControlAttrs) {
        let entity = this._fetchEntityForAccessCheck(storePayload, updatedAccessControlAttrs);
        let toRoute = `${this.modulePlural}.view`;
        let moduleTranslated = this.intl.t(`fs.modules.${this.module}`);

        if(!this.currentUser.hasScopedAbilities([this.options.viewAccess], entity)) {
            this.flashMessages.danger(this.intl.t('fs.tcpr_common.details.auto_refresh.aar_redirect_message', {
                 module : moduleTranslated 
            }), AAR_REDIRECT_MSG_PROPS);
            this._terminate(true);
            later(() => this.router.replaceWith(toRoute), AAR_REDIRECT_MSG_PROPS.timeout);
        }
    }

    /**
     * @description 
     * Terminates AAR
     */ 
    _terminate(disablePropertySubmit = false) {
        this.terminated = true;
        this.storeChangesYetToPush = false;

        if(disablePropertySubmit) {
            this.disablePropertySubmit = true;
        }
    }

    /**
     * @description 
     * Fetches entity data for access check
     */ 
    _fetchEntityForAccessCheck(storePayload, updatedAccessControlAttrs) {
        let entity = this.model.toJSON();
        let changedAttrs = this.model.changedAttributes();
        let rtsUpdate = {};

        // not considering dirty attributes for access check
        for (let attr in changedAttrs) {
            entity[attr] = changedAttrs[attr][0];
        }

        // generate RTS payload for access check
        updatedAccessControlAttrs.forEach(attr => {
            rtsUpdate[camelize(attr)] = storePayload[attr];
        });

        // workspace data is needed for access check
        if(storePayload['workspace_id']) {
            rtsUpdate['workspaceId'] = storePayload['workspace_id'];
        }

        return { ...entity, ...rtsUpdate, constructor: { modelName: this.module }};
    }

    /**
     * @description 
     * Triggers timer used to show count down for auto refresh in property pane update button
     */ 
    _triggerTimer() {
        // ms to s conversion
        this.timer = this.options.delay / 1000;
        this.timerInterval = setInterval(() => {
            this.timer = this.timer - 1;
            // ensure timer is never negative
            if(this.timer <= 0) {
                clearInterval(this.timerInterval);
            }
        }, 1000);
    }

    /**
     * @description 
     * This method is used to reflect the AAR updates to user post 3s hold
     */ 
    _pushChangesToStore() {
        if(!this.storeChangesYetToPush || this.terminated) return;
        let currentCustomFields = this.model.customFields;
        let hasConflict;

        const conflictHandlingParams = {
            model: this.model,
            changedCustomFields: this.changedCustomFields,
            fieldConfigs: this.fieldConfigs,
            fieldsUpdated: this.fieldsUpdatedCache,
            storePayload: this.storePayloadCache,
            groupsAndAgents: { groups: this.store.peekAll('group').toArray(), agents: this.store.peekAll('agent').toArray() },
            dateService: { moment: this.moment, dateTimeFormats: this.dateTimeFormats }
        };
        setConflictInUpdatedFields(conflictHandlingParams);

        if(this.storePayloadCache.custom_fields) {
            this.storePayloadCache.custom_fields = {...currentCustomFields, ...this.storePayloadCache.custom_fields}
        }

        conditionalLogger.group('[AAR]: accumulated data post 3s hold');
        conditionalLogger.log('form field config formed: ', this.fieldsUpdatedCache);
        conditionalLogger.log('store payload generated: ', this.storePayloadCache);
        conditionalLogger.groupEnd();

        this.store.pushPayload({[this.module]:this.storePayloadCache});
        this.fieldsUpdated = {...this.fieldsUpdated, ...this.fieldsUpdatedCache};
        this.lastUpdate = this.fieldsUpdatedCache;
        hasConflict = Object.values(this.lastUpdate).some(field => field.hasConflict);

        this._emptyCaches();
        this._announceUpdates();

        setTimeout(() => {
            // Setting `notLatest` after a timeout. This is to prevent fields from highlighting again every time formSchema is updated
            this._setNotLatest(this.fieldsUpdated);
        });

        trackInAnalytics({eventName: 'auto_refresh_update'});
        if(hasConflict) {
            trackInAnalytics({eventName: 'auto_refresh_conflict'});
        }
    }

    _emptyCaches() {
        this.fieldsUpdatedCache = {};
        this.storePayloadCache = {};
        this.storeChangesYetToPush = false;
        clearInterval(this.timerInterval);
        cancel(this.updateLater);
    }

    _announceUpdates() {
        let hasConflict = Object.values(this.lastUpdate).some(field => field.hasConflict);
        let message = this.intl.t('fs.tcpr_common.details.auto_refresh.aar_announcer_msg');

        if(hasConflict) {
            message  += this.intl.t('fs.tcpr_common.details.auto_refresh.aar_announcer_msg_conflict');
        }

        this.announcer.a(message);
    }

    _restrictFrequentUpdates() {
        if(this.previousUpdateJustApplied) {
            this.numberOfFrequentUpdates++;
        } else {
            this.numberOfFrequentUpdates = 0;
        }

        if(this.numberOfFrequentUpdates >= FREQUENT_UPDATE_THRESHOLD) {
            this._terminate();
            this._throwTerminateWarning('update_frequency');
        }

        this.previousUpdateJustApplied = true;
        cancel(this.frequentUpdateLater);
        this.frequentUpdateLater = later(() => {
            this.previousUpdateJustApplied = false;
        }, this.options.delay + this.options.delay * 2/3);
    }

    /**
     * @description 
     * Generates fieldsUpdated object, used in property-form component for displaying updated field tooltip
     */
    _fetchUpdatedFieldMap(rtsPayload, storePayload, previousState) {
        let modelChanges = this._fetchModelChanges(rtsPayload);
        let updatedCustomFields = {};
        let fieldsUpdated = {};

        for (let field in modelChanges) {
            let deCamelisedField = underscore(field);
            let camelisedField = camelize(field);

            if(this.options.propPaneAttrs.includes(deCamelisedField)) {
                const fieldConfig = this.fieldConfigs.find(fieldConfig => (FIELD_NAME_ALIAS[fieldConfig.name] ?? fieldConfig.name) === deCamelisedField);
                fieldsUpdated[camelize(deCamelisedField)] = {
                    fieldConfig,
                    previousValueInModel: this.model.get(camelisedField),
                    previousValue: previousState[deCamelisedField], // Previous value in RTS payload
                    value: storePayload[deCamelisedField],
                    updatedBy: rtsPayload.actor
                };
            }
        }

        if(modelChanges.custom_fields?.length) {  
            // generates custom fields data to update in "fieldsUpdated" from RTS payload  
            updatedCustomFields = fetchUpdatedCustomFieldMap(modelChanges.custom_fields, this.fieldConfigs, this.model, rtsPayload.actor, storePayload, previousState);
            Object.keys(updatedCustomFields).forEach(fieldName => {
                fieldsUpdated[`customFields.${fieldName}`] = updatedCustomFields[fieldName];
            });
        }

        return fieldsUpdated;
    }

    /**
     * @description 
     * Shows terminate warning on few scenarios (eg: entity workspace change)
     */
    _throwTerminateWarning(updatedStopAttr) {
        let messagesList = [
            { text: this.options.stopMessages[updatedStopAttr] }
        ];
        let refreshMessageList = [
            { text: this.intl.t('fs.tcpr_common.details.auto_refresh.aar_terminated_msg_1') },
            {
                link: {
                    text: this.intl.t('fs.tcpr_common.details.auto_refresh.aar_terminated_msg_2'),
                    action: () => getOwner(this).lookup(`route:${this.modulePlural}.show`).refresh()
                }
            },
            { text: this.intl.t('fs.tcpr_common.details.auto_refresh.aar_terminated_msg_3') }
        ]

        if(updatedStopAttr !== 'update_frequency') {
            messagesList = [...messagesList, ...refreshMessageList];
        }

        this.terminatedFlashMessage?.destroyMessage();
        this.terminatedFlashMessage = this.flashMessages.warning(null, {messages: messagesList, sticky: true, class: 'auto-refresh-terminated'}).getFlashObject();
    }


    _fetchModelChanges(rtsPayload) {
        // for debugging, its easier to maintain parsed payload
        let modelChanges =  (typeof rtsPayload.extra === 'string')
            ? JSON.parse(JSON.parse(rtsPayload.extra).model_changes)
            : rtsPayload.extra.model_changes;

        handleAgentInModelChanges(modelChanges);

        return modelChanges;
    }
    
    /**
     * @description 
     * Generates storePayload object, used in store.pushPayload to update the store
     * @param fetchPrevious true - returns previous value, false - returns current/new value
     */
    async _fetchStorePayload(rtsPayload, fetchPrevious) {
        let storePayload = { id: this.context.id };
        let modelChanges = this._fetchModelChanges(rtsPayload);

        for (let field in modelChanges) {
            let deCamelisedField = underscore(field);

            if(this.options.propPaneAttrs.includes(deCamelisedField)) {
                storePayload[deCamelisedField] = modelChanges[field][fetchPrevious ? 0 : 1];
                this._handleSpecialDefaultFields(field, storePayload, rtsPayload);
            }
        }

        if(modelChanges.custom_fields?.length) {
            let fetchEntityFromDB = this._generateFetchEntityRequest();
            // generates custom fields store payload from RTS payload 
            let updatedCustomFields = await handleCustomFields(modelChanges.custom_fields, this.fieldConfigs, fetchEntityFromDB, fetchPrevious);

            storePayload['custom_fields'] = {...updatedCustomFields};
        }

        return storePayload;
    }

    /**
     * @description 
     * Entity details API used in some scenarios to fetch entity data (eg: on textual field update through AAR)
     */
    _generateFetchEntityRequest() {
        return () => this.fetch.request(`${this.modulePlural}/${this.context.id}`).then(
            response => response[this.module]
        ).catch(() => ({}));
    }

    /**
     * @description 
     * Special handling to generate store payload
     */
    _handleSpecialDefaultFields(field, storePayload, rtsPayload) {
        handleSpecialDefaultFields(this.module, field, storePayload, rtsPayload, this.isDeptSearchEnabled, this.store);
    }

    /**
     * @description 
     * script to trigger this event:  window.postMessage({ action: 'auto-refresh', rtsPayload }, window.location.origin);
     */
    @action
    _onPostEvent(e) {
        if ( e.origin !== window.location.origin ) {
            return;
        }
        if(e.data.action === 'auto-refresh') {
            this.triggerNotification(e.data.payload);
        }
    }

    @action
    _onFocusListener() {
        this._pushChangesToStore();
    }
}
