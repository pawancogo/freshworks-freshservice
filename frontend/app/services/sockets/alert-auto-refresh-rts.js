import { tracked } from '@glimmer/tracking';
import Service, { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { sendEvent } from '@ember/object/events';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';

/**
 * @class SocketsAlertAutoRefreshRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Alerts Autorefresh
 */
export default class SocketsAlertAutoRefreshRtsService extends Service {
	@service fetch;

	/**
	 * Unique channel name for the alerts
	 */
	alertAutoRefreshChannelName = "fs_alerts";
	_socketActionsRts = null;

	/**
	 * List of newly created and updated alerts
	 */
	@tracked createdAlerts = A([]);
	@tracked updatedAlerts = A([]);

	/**
	 * Returns list of channel names along with options
	 * and messageHandler callback
	 */
	get _rtsChannels() {
		return [
			{
				channelName: this.alertAutoRefreshChannelName,
				options: {
					opt: 0, // subscribe to main channel only
					messageHandler: this._autoRefreshMessageHandler.bind(this),
				},
			},
		];
	}

	/**
	 * Fetches RTS account info and initilizes the RTS socket
	 * via 'socket-actions-rts' service
	 *
	 * @public
	 * @method initializeRTSConnection
	 */
	initializeRTSConnection() {
		let options = this._rtsChannels;

		this._socketActionsRts = new SocketActionsRts(this, 'fs_alerts');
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
	 * Resets existing alert notifications (used when refreshing via icon)
	 *
	 * @public
	 * @method resetAlerts
	 */
	resetAlerts() {
		this.createdAlerts = A([]);
		this.updatedAlerts = A([]);
	}

	/**
	 * Resets existing alert notifications and unsubscribes
	 *
	 * @private
	 * @method _resetAndUnsubscribeChannels
	 * @param {Boolean} shouldCloseSocket
	 */
	_resetAndUnsubscribeChannels(shouldCloseSocket) {
		this.resetAlerts();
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
		let msg = JSON.parse(data.msg);
		let payload = JSON.parse(msg.payload);
		this._updateAlertNotification(payload);
	}

	/**
	 * Updates alert notifications based on type
	 *
	 * @private
	 * @method _updateAlertNotification
	 * @param {Object} data {notification_type, actor, object, id, account_id, extra: {}}
	 */
	_updateAlertNotification({ notification_type, actor, extra }) {
		notification_type === "alert_create" &&
			this.createdAlerts.pushObject(actor);
		if(notification_type === "alert_update") {
			if(extra){
				let extraObj = JSON.parse(extra);
				// Check the alert is already exist or not. Because an alert can be updated multipls times.
				// To maintain uniquenesss check for existance and pushing the alert id.
				if(extraObj && extraObj.alert_display_id && !this.updatedAlerts.includes(extraObj.alert_display_id)){
					this.updatedAlerts.pushObject(extraObj.alert_display_id);
					sendEvent(this, "updatedAlerts");
				}
			}
		}
	}
}
