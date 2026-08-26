/* eslint-disable no-console */
import Service, { inject as service } from '@ember/service';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';
import ENV from 'freshservice/config/environment';

const RTS_SOURCE = "freddy";
const RTS_INITIAL_PARAMS = [
	[{ channelName: '*' }],
	{ autoSubscribeAfterInit: false }
]


/**
 * @class SocketsFreddyTransaltionRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Freddy Translation Service
 */
export default class SocketsFreddyTransalationRTS extends Service {

    _socketActionsRts 	= null;
		autoSubscribeParams = null;
		isSocketConnected 	= null;
		hasInited           = false;

		// For Debugging
		debug            = (ENV.environment === 'development') || (window?.localStorage?.getItem('debug_ui') === 'true');
		consoleMsgPrefix = '🤖 ⽀ Freddy Translate RTS :';
		log = this.debug ? console.log.bind(console) : () => {};

    @service currentAccount;

    get isIniting() {
      return this._socketActionsRts?.isIniting;
    }

    get isInited() {
        return this._socketActionsRts?.isInited;
    }

    _setupReferences() {
        this._socketActionsRts = new SocketActionsRts(this, RTS_SOURCE);
				this.hasInited = true;
    }

    _removeReferences() {
        delete this._socketActionsRts;

				//Resetting isSocketConnected
				this.isSocketConnected = null;
				this.hasInited  = false;
    }

    initializeRTSConnection(channelNames) {
				this._setupReferences();
				RTS_INITIAL_PARAMS[0] = channelNames.map(channelName => ({ channelName }));
        this._socketActionsRts.fetchRTSAccountInfo(...RTS_INITIAL_PARAMS);
				this._socketActionsRts._onSocketConnection = this._onSocketConnection.bind(this);
    }

		getTracerIndex(){
			return this._socketActionsRts?.rtsInstance?.traceId;
		}

    /**
     * @private
     * @method resetAndUnsubscribeChannels
     */
    _resetAndUnsubscribeChannels(shouldCloseSocket , callbacks={} ) {
        this._socketActionsRts?.unsubscribeChannels(shouldCloseSocket, callbacks);
        if(shouldCloseSocket){
					this._removeReferences();
				}
    }

    /* @public */
    subscribeChannel(channelName, callback, options) {
      if (this.isSocketConnected) {
				this.log(this.consoleMsgPrefix, '🏁 Initiating Channel Subscription');
				this._socketActionsRts?.subscribeToChannel(channelName, callback, options);
			}
			else {
				this.log(this.consoleMsgPrefix, '📵 RTS Connection unavailable. Waiting for RTS 🙇‍♂️');
				this.autoSubscribeParams = [channelName, callback, options];
			}
    }

    /* @public */
    unsubscribeChannel(channelName, callback, options) {
        this._socketActionsRts?.unsubscribeChannel(channelName, callback, options);
    }

    /**
     * Unsubscribes from all channels and terminates the socket
     *
     * @public
     * @method closeRTSConnection
     * @param shouldCloseSocket {Boolean} defaults to true
     * @param callbacks {eachChannelCb:Function, socketCloseCb: Function}
     */
    closeRTSConnection(shouldCloseSocket=true, callbacks) {
        this._resetAndUnsubscribeChannels(shouldCloseSocket, callbacks);
    }

		_onSocketConnection() {
			this.isSocketConnected = true;
			this.log(this.consoleMsgPrefix, '✅ RTS Connected!');

			if(this.autoSubscribeParams) {
				this.log(this.consoleMsgPrefix, '🏁 Initiating Channel Subscription after connected 🧲');
				this.subscribeChannel(...this.autoSubscribeParams);
				this.autoSubscribeParams = null;
			}
		}
}
