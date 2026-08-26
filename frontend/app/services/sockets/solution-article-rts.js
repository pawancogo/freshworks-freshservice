/* eslint-disable no-console */
import Service, { inject as service } from '@ember/service';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';
import { RTS_SOURCE, RTS_INITIAL_PARAMS } from 'freshservice/constants/solutions/article-generation';

/**
 * @class SocketsSolutionsRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Solution Article generation
 */
export default class SocketsSolutionArticleRtsService extends Service {

    _socketActionsRts 	= null;
		autoSubscribeParams = null;
		isSocketConnected 	= null;

    @service currentAccount;
    @service('sockets.writing-assistant-freddy-rts') _writingAssistantFreddyRts;

    get isIniting() {
      return this._socketActionsRts?.isIniting;
    }

    get isInited() {
        return this._socketActionsRts?.isInited;
    }

    _setupReferences() {
        this._socketActionsRts = new SocketActionsRts(this, RTS_SOURCE);
        this._writingAssistantFreddyRts.setContext(this._socketActionsRts);
    }

    _removeReferences() {
        delete this._socketActionsRts;

				//Resetting isSocketConnected
				this.isSocketConnected = null;
        this._writingAssistantFreddyRts.removeContext();
    }

    initializeRTSConnection() {
				this._setupReferences();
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
				console.log('🤖 SA Gen: 🏁 Initiating Channel Subscription');
				this._socketActionsRts?.subscribeToChannel(channelName, callback, options);
			}
			else {
				console.log('🤖 SA Gen: 📵 RTS Connection unavailable. Waiting for RTS 🙇‍♂️');
				this.autoSubscribeParams = [channelName, callback, options]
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
			console.log('🤖 SA Gen: ✅ RTS Connected!');

			if(this.autoSubscribeParams) {
				console.log('🤖 SA Gen: 🏁 Initiating Channel Subscription after connected 🧲');
				this.subscribeChannel(...this.autoSubscribeParams);
				this.autoSubscribeParams = null;
			}
		}
}
