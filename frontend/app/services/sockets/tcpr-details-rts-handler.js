import Service, { inject as service } from '@ember/service';

import { action } from '@ember/object';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';

import ENV from 'freshservice/config/environment';

import { generateConstantsForEntity, AAR_PROP_PANE_ATTRS, 
    AAR_STOP_ATTRS, AAR_STOP_MESSAGE, 
    AAR_ACCESS_CONTROL_ATTRS, AAR_REFLECT_DELAY, AAR_REFLECT_DELAY_TEST_ENV
 } from 'freshservice/constants/tcpr/details/auto-refresh';

let ENTITY_CONSTANTS = {};

export default class TCPRDetailsRtsHandlerService extends Service {
    entityDisplayId = '';
    moduleName = '';

    @service currentUser;
    @service currentAccount;
    @service intl;
    @service('sockets.advanced-auto-refresh') _advancedAutoRefresh;

    @tracked visible;
    @tracked entityUpdates = 0;
    @tracked createdConversations = 0;

    get isAutoRefreshEnabled() {
        return this.moduleName === 'change';
    }

    @action
    channels() {
        return {
            channelName: `${ENTITY_CONSTANTS.CHANNEL.NAMESPACE}${this.entityDisplayId}`,
            options: {
                opt: ENTITY_CONSTANTS.CHANNEL.OPT,
                messageHandler: this.autoRefreshMessageHandler,
            }
        }
    }

    @action
    setContext(moduleName, displayId) {
        this.entityDisplayId = displayId;
        this.moduleName = moduleName;
        ENTITY_CONSTANTS = generateConstantsForEntity(moduleName);
        if(this.isAutoRefreshEnabled) {
            this._advancedAutoRefresh.setContext(this.getChangeAutoRefreshContext(this.moduleName , this.entityDisplayId));
        }
    }

    @action
    removeContext() {
        if (this.isAutoRefreshEnabled) {
            this._advancedAutoRefresh.resetContext();
        }
    }

    @action
    getChangeAutoRefreshContext(moduleName, displayId) {
        return {
            module: moduleName,
            id: displayId,
            options: {
                propPaneAttrs: AAR_PROP_PANE_ATTRS[moduleName],
                stopAttrs: AAR_STOP_ATTRS[moduleName],
                stopMessages: AAR_STOP_MESSAGE(this.intl)[moduleName],
                accessControlAttrs: AAR_ACCESS_CONTROL_ATTRS[moduleName],
                viewAccess: 'view_changes',
                delay: ENV.environment === 'test' ? AAR_REFLECT_DELAY_TEST_ENV : AAR_REFLECT_DELAY
            }
        }
    }

    @action
    autoRefreshMessageHandler(data) {
        try {
            let msg = JSON.parse(data.msg);
            let payload = JSON.parse(msg.payload);
            let message = JSON.parse(payload.extra);

            this.updateEntityNotification({
                // merge data like ticket module, model_properties is a newly added attribute in PR#17310
                message: Object.assign(message, JSON.parse(message.model_properties || '{}')),
                modelChanges: JSON.parse(message.model_changes),
                payload
            }, payload.notification_type);

        } catch(e) {
            /* eslint-disable no-console */
            console.log(e);
        }
    }

    @action
    updateEntityNotification({ message, modelChanges, payload }, payloadType) {
        let type = ENTITY_CONSTANTS.ENTITY_UPDATE;

        // Do not show update if different entity or for same user updates
        if (+this.entityDisplayId !== +message.display_id || +this.currentUser.userId === +message.actor_id) return;

        if(this.isAutoRefreshEnabled && payloadType === ENTITY_CONSTANTS.ENTITY_UPDATE) {
            this._advancedAutoRefresh.triggerNotification(payload);
        }
        
        // Check for Workspace change
        if (payloadType === ENTITY_CONSTANTS.ENTITY_UPDATE && modelChanges.workspace_id != null) {
            this.entityUpdates = this.entityUpdates + this.actualChangesCount(modelChanges);
            this.visible = true;
            return;
        } else if (payloadType === ENTITY_CONSTANTS.NOTE_CREATE || payloadType === ENTITY_CONSTANTS.NOTE_UPDATE) {
            type = message.category === ENTITY_CONSTANTS.PUBLIC ? ENTITY_CONSTANTS.BROADCAST_NOTE : ENTITY_CONSTANTS.PRIVATE_NOTE;
        } else if (payloadType === ENTITY_CONSTANTS.TASK_CREATE || payloadType === ENTITY_CONSTANTS.TASK_UPDATE) {
            type = ENTITY_CONSTANTS.TASK_UPDATE;
        } else if (modelChanges.attached != null || modelChanges.detached != null) {
            type = ENTITY_CONSTANTS.ENTITY_ASSOCIATION;
        } else if (modelChanges.assets != null) {
            type = ENTITY_CONSTANTS.ENTITY_ASSET;
        } else if (modelChanges.approval_status != null) {
            type = ENTITY_CONSTANTS.ENTITY_APPROVAL;
        }
        this.updateCount(type, modelChanges);
        this.visible = true;
    }

    @action
    updateCount(type, params) {
        if (ENTITY_CONSTANTS.CONVERSATIONS_GROUP.includes(type)) {
            this.createdConversations = this.createdConversations + 1;
        } else if (ENTITY_CONSTANTS.UPDATES_GROUP.includes(type)) {
            let incr = type === ENTITY_CONSTANTS.ENTITY_UPDATE ? this.actualChangesCount(params) : 1;
            this.entityUpdates = this.entityUpdates + incr;
        }
    }

    @action
    resetUpdates(transition) {
        this.createdConversations = 0;
        this.entityUpdates = 0;
        if(this.isAutoRefreshEnabled && !transition) {
            this._advancedAutoRefresh.resetUpdates();
            // clear AAR terminated flash message
            this._advancedAutoRefresh.terminatedFlashMessage?.destroyMessage();
        }
    }

    @action
    actualChangesCount(params) {
        let changeCnt = Object.keys(params).length;

        if(changeCnt === 0) return 0;

        // Decrement by 1 if duplicates are available
        for (let m = 0; m < ENTITY_CONSTANTS.DUPLICATE_ATTR_LIST.length; m++) {
            if (isPresent(params[ENTITY_CONSTANTS.DUPLICATE_ATTR_LIST[m]])) {
                changeCnt--;
            }
        }

        // Decrement by 1 if attribute's alias are available
        for (let i = 0; i < ENTITY_CONSTANTS.ATTRIBUTES_LIST.length; i++) {
            if (isPresent(params[ENTITY_CONSTANTS.ATTRIBUTES_LIST[i][0]]) && isPresent(params[ENTITY_CONSTANTS.ATTRIBUTES_LIST[i][1]])) {
                changeCnt--;
            }
        }

        // all custom fields handling, no section fields in PCR
        if('custom_fields' in params) {
            changeCnt += params['custom_fields'].length;
            // remove custom fields key from count
            --changeCnt;
        }

        return changeCnt > 0 ? changeCnt : 1;
    }
}