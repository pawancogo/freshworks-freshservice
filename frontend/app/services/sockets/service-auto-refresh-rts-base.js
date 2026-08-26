import Service from '@ember/service';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';

/**
 * @class SocketsServiceAutoRefreshRtsBaseService
 *
 * @description Parent class of service-auto-refresh-rts.js, which instantiates the RTS socket layer using SocketActionsRts for Services Autorefresh
 */
export default class SocketsServiceAutoRefreshRtsBaseService extends Service {
	
	_socketActionsRts = null;

	// To be specified in the child class. Mandatory.
	autoRefreshChannelName = null;

	/**
	 * Returns list of channel names along with options
	 * and messageHandler callback
	 */
	get _rtsChannels() {
		assert(
			`'autoRefreshChannelName' is mandatory and is expected to be of type String and should be present in extending class`,
			isPresent(this.autoRefreshChannelName) &&
				typeof this.autoRefreshChannelName === 'string'
		);
		// Extend: Implementation in child class
		const channelName = this.autoRefreshChannelName;
		return [
			{
				channelName,
				options: {
					opt: 0, // subscribe to main channel only
					messageHandler: this._autoRefreshMessageHandler.bind(this),
				},
			},
		];
	}

	/**
	 * Fetches RTS account info and initializes the RTS socket
	 * via 'socket-actions-rts' service
	 *
	 * @public
	 * @method initializeRTSConnection
	 */
	initializeRTSConnection() {
		const options = this._rtsChannels;

		this._socketActionsRts = new SocketActionsRts(this, 'fs_services');
		this._socketActionsRts.fetchRTSAccountInfo(options);
	}

	/**
	 * Unsubscribes from all channels and terminates the socket
	 *
	 * @public
	 * @method closeRTSConnection
	 */
	closeRTSConnection() {
		this._resetAndUnsubscribeChannels(true);
	}

	/**
	 * Resets existing notifications and unsubscribes
	 *
	 * @private
	 * @method _resetAndUnsubscribeChannels
	 * @param {Boolean} shouldCloseSocket
	 */
	_resetAndUnsubscribeChannels(shouldCloseSocket) {
		// Extend: Implementation in child class
		this.resetAction?.();
		this._socketActionsRts.unsubscribeChannels(shouldCloseSocket);
		delete this._socketActionsRts;
	}

	/**
	 * Socket onmessage handler
	 *
	 * @private
	 * @method _autoRefreshMessageHandler
	 * @param {Object} data
	 */
	_autoRefreshMessageHandler(data) {
		const msg = JSON.parse(data.msg);
		const payload = JSON.parse(msg.payload);
		// Extend: Implementation in child class
		this.updateNotification?.(payload);
	}
}
