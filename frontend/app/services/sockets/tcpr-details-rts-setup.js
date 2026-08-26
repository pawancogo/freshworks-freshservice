import Service, { inject as service } from '@ember/service';

import { action } from '@ember/object';

import SocketActionsRts from 'freshservice/Class/socket-actions-rts';

export default class TCPRDetailsRtsSetupService extends Service {
    moduleName;
    entityDisplayId;
    socketActionsRts = null;

    @service currentAccount;
    @service('sockets.tcpr-details-rts-handler') rtsHandler;
    @service('sockets.writing-assistant-freddy-rts') writingAssistantFreddyRts;

    get areChannelsSubscribed() {
        return this.socketActionsRts?.areChannelsSubscribed;
    }

    get isIniting() {
      return this.socketActionsRts?.isIniting;
    }
    
    get isInited() {
        return this.socketActionsRts?.isInited;
    }

    // public method to reuse RTS from entity new page and initialize channels and setup context
    reUseRTS(entityDisplayId) {
        if(entityDisplayId) {
            this._setContextForConsumers(this.moduleName, entityDisplayId, this.socketActionsRts);
            let { channelOptions } = this.prepareChannelOptions(entityDisplayId);
            this.subscribeChannels(channelOptions);
        }
    }

    // any new features requiring to use the instance of the RTS, add in below method
    _setContextForConsumers(moduleName, entityDisplayId, socketActionsRts) {
        this.rtsHandler.setContext(moduleName, entityDisplayId);
        this.writingAssistantFreddyRts.setContext(socketActionsRts);
    }

    _writingAssistantChannels() {
        return this.currentAccount.isWritingAssistantEnabled ? this.writingAssistantFreddyRts.channels() : [];
    }

    _autoRefreshChannels(skip) {
        return skip ? [] : [this.rtsHandler.channels()];
    }

    _setupReferences(moduleName, entityDisplayId) {
        this.socketActionsRts = new SocketActionsRts(this, `${moduleName}_details`);
        this._setContextForConsumers(moduleName, entityDisplayId, this.socketActionsRts);
    }

    _removeReferences() {
        delete this.socketActionsRts;
        this.writingAssistantFreddyRts.removeContext();
        this.rtsHandler.removeContext();
    }

    _resetAndUnsubscribeChannels(shouldCloseSocket) {
        this.resetTCPRDetails();
        this.socketActionsRts?.unsubscribeChannels(shouldCloseSocket, {});
        this._removeReferences();
    }
        
    // public methods
    prepareChannelOptions(entityDisplayId, skipAutoRefresh = false) {
        let channelOptions, extras;
	
        if(entityDisplayId) {
            channelOptions = [
                ...this._autoRefreshChannels(skipAutoRefresh),
                ...this._writingAssistantChannels()
            ];
        } else {
            /**
             * Not passing entityDisplayId implies an attempt by the caller, to eager-establish RTS 
             * and do not need subscription of channels at this point in time
             */
            channelOptions = [{ channelName: '*' }];
            extras = { autoSubscribeAfterInit: false };
        }

        return { channelOptions, extras };
    }

    initializeRTSConnection(entityDisplayId, options = {}) {
        this.moduleName = options.moduleName;
        this.entityDisplayId = entityDisplayId;

        // Skip new connection, if already inited ?
        if (options?.reuseInstanceIfExisting && this.socketActionsRts && this.socketActionsRts.isIniting) return;

        this._setupReferences(options.moduleName, entityDisplayId);
        let { channelOptions, extras } = this.prepareChannelOptions(entityDisplayId, options?.skipAutoRefresh);
	
        this.socketActionsRts.fetchRTSAccountInfo(channelOptions, extras);
    }

    subscribeChannels(channels) {
        this.socketActionsRts.subscribeToChannels(channels);
    }

    closeRTSConnection(shouldCloseSocket) {
        this._resetAndUnsubscribeChannels(shouldCloseSocket);
    }

    @action
    resetTCPRDetails(transition) {
        let params = transition?.to?.params;

        // If route's queryParams alone changed, then no need to reset existing rts data.
        if(params && (this.entityDisplayId == params[`${this.moduleName}_id`])) return;

        this.rtsHandler.resetUpdates(transition);
    }
}
