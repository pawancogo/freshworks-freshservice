import Service, { inject as service } from '@ember/service';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';

/**
 * @class SocketsAlertIntegrationDetailsRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Integration Details - Payload Awaiter
 */
export default class SocketsAlertIntegrationDetailsRtsService extends Service {
    ticketDisplayId;

    _socketActionsRts = null;

    @service('sockets.alert-integration.payload-awaiter-rts') _payloadAwaiterRts;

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

    get socketActionsRts() {
      return this._socketActionsRts;
    }

    _payloadAwaiterChannels() {
        return this._payloadAwaiterRts.channels();
    }

    _setupReferences() {
        this._socketActionsRts = new SocketActionsRts(this, 'fs_ams_integration_auto_payload');
				this._payloadAwaiterRts.setContext(this._socketActionsRts);
    }

    _removeReferences() {
        delete this._socketActionsRts;
				this._payloadAwaiterRts.removeContext();
    }

    prepareChannelOptions() {
        const channelOptions = this._payloadAwaiterChannels()

        return { channelOptions };
    }

    initializeRTSConnection(options = {}) {
				const {
					reuseInstanceIfExisting = false // Skip new connection, if already inited
				} = options;

        if (reuseInstanceIfExisting && this._socketActionsRts && this._socketActionsRts.isIniting) {
            return;
        }

        this._setupReferences();
        let { channelOptions, extras } = this.prepareChannelOptions();

        this._socketActionsRts.fetchRTSAccountInfo(channelOptions, extras);
    }

    /**
     * @private
     * @method resetAndUnsubscribeChannels
     */
    _resetAndUnsubscribeChannels(shouldCloseSocket) {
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
    closeRTSConnection(shouldCloseSocket) {
        this._resetAndUnsubscribeChannels(shouldCloseSocket);
    }
}
