import Service, { inject as service } from '@ember/service';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';

/**
 * @class SocketsLegacyMaintenanceRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Legacy Maintenance Window
 */
export default class SocketsLegacyMaintenanceRtsService extends Service {

    _socketActionsRts = null;

    @service('sockets.writing-assistant-freddy-rts') _writingAssistantFreddyRts;
    @service currentAccount;

    get areChannelsSubscribed() {
        return this._socketActionsRts?.areChannelsSubscribed;
    }

    get isIniting() {
      return this._socketActionsRts?.isIniting;
    }
    
    get isInited() {
        return this._socketActionsRts?.isInited;
    }

    _writingAssistantChannels() {
        if (this.currentAccount.isWritingAssistantEnabled) {
            return this._writingAssistantFreddyRts.channels();
        }
        return [];
    }

    _setupReferences() {
        this._socketActionsRts = new SocketActionsRts(this, 'maintenance_window');
        this._writingAssistantFreddyRts.setContext(this._socketActionsRts);
    }

    _removeReferences() {
        delete this._socketActionsRts;
        this._writingAssistantFreddyRts.removeContext();
    }

    

    initializeRTSConnection(options = {}) {
        // Skip new connection, if already inited ?
        if (options?.reuseInstanceIfExisting && this._socketActionsRts && this._socketActionsRts.isIniting) {
            return;
        }

        this._setupReferences();
	
        this._socketActionsRts.fetchRTSAccountInfo([{ channelName: '*' }], { autoSubscribeAfterInit: false });
    }



    /**
     * @private
     * @method resetAndUnsubscribeChannels
     */
    _resetAndUnsubscribeChannels(shouldCloseSocket /*, callbacks */) {
        this._socketActionsRts?.unsubscribeChannels(shouldCloseSocket, {});
        this._removeReferences();
    }
    
    /* @public */
    subscribeChannels(channels) {
        this._socketActionsRts.subscribeToChannels(channels);
    }

    /**
     * Unsubscribes from all channels and terminates the socket
     *
     * @public
     * @method closeRTSConnection
     * @param shouldCloseSocket {Boolean}
     * @param callbacks {eachChannelCb:Function, socketCloseCb: Function}
     */
    closeRTSConnection(shouldCloseSocket, callbacks) {
        this._resetAndUnsubscribeChannels(shouldCloseSocket, callbacks);
    }
}
