import Service, { inject as service } from '@ember/service';
import { action } from '@ember/object';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';
import { TICKET_CHANNELS } from 'freshservice/constants/tickets/auto-refresh';
import { TICKET_UPDATE } from 'freshservice/constants/tickets/details-auto-refresh';
import { FREDDY_ERROR_RESPONSE, FREDDY_CALLBACK_ERROR_RESPONSE } from 'freshservice/constants/post-incident-report';

/**
 * @class SocketsPirNewRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for PIR New to identify Freddy created PIR
 */
const CALLBACK_OPT_TYPE = 513;
export default class SocketsPirNewRtsService extends Service {
	ticketDisplayId;

	callback = null;

	_socketActionsRts = null;

	@service flashMessages;
	@service intl;

	getTracerIndex() {
		return this._socketActionsRts?.rtsInstance?.traceId;
	}

	getChannelName() {
		return `${TICKET_CHANNELS.ticketRefreshScope}${this.ticketDisplayId}`;
	}

	get isConnected() {
		return this._socketActionsRts?.isConnected;
	}

	get rtsChannels() {
		let channelOption = {
			channelName: '',
			options: {
				opt: CALLBACK_OPT_TYPE,
				messageHandler: this.autoRefreshMessageHandler.bind(this),
			}
		};

		// ticket autorefresh channel
		channelOption.channelName = this.getChannelName();

		return channelOption;
	}

	_setupReferences() {
		this._socketActionsRts = new SocketActionsRts(this, 'ticket_details');
	}

	_removeReferences() {
		delete this._socketActionsRts;
	}

	channels(ticketDisplayId) {
		this.ticketDisplayId = ticketDisplayId;
		return this.rtsChannels;
	}

	prepareChannelOptions(ticketDisplayId) {
		let channelOptions;

		this.ticketDisplayId = ticketDisplayId;
		channelOptions = [this.channels(this.ticketDisplayId)];

		return { channelOptions };
	}

	// options = {reuseInstanceIfExisting}
	initializeRTSConnection(ticketDisplayId, options = {}) {
		// Skip new connection, if already inited ?
		if (options?.reuseInstanceIfExisting && this._socketActionsRts && this._socketActionsRts.isIniting) {
			return;
		}
		if (options?.callback) {
			this.callback = options?.callback;
		}
		this._setupReferences();
		let { channelOptions } = this.prepareChannelOptions(ticketDisplayId);

		this._socketActionsRts.fetchRTSAccountInfo(channelOptions, options);
	}

	subscribeChannels() {
		const channelOptions = [this.channels(this.ticketDisplayId)];
		this._socketActionsRts.subscribeToChannels(channelOptions);
	}

	autoRefreshMessageHandler(data) {
		const msg = JSON.parse(data.msg);
		if(msg.payload) {
			const payload = JSON.parse(msg.payload);
			this.redirectToPirEdit(payload);
		}
		else if(msg.errors) {
			const errorMsg = FREDDY_CALLBACK_ERROR_RESPONSE[msg.errors.code.toUpperCase()] || FREDDY_ERROR_RESPONSE[msg.errors.key] || 'fs.errors.something_went_wrong';
			this.flashMessages.danger(this.intl.t(errorMsg), {
				sticky: true
			});
			this.callback?.(msg);
		}
	}

	/**
		 * Triggers the callback function if we encounter addition of Post incident report by freddy
		 *
		 * @private
		 * @method updateTicketNotification
		 */
	redirectToPirEdit(payload) {
		const message = JSON.parse(payload.extra);
		if(message) {
			const payloadType = payload.notification_type;
			const modelChanges = JSON.parse(message.model_changes);
			const addedPIR = modelChanges.post_incident_report?.added;

			if (payloadType === TICKET_UPDATE && addedPIR?.id) {
				this.callback?.(addedPIR);
			}
		}
	}

	/**
	 * Removes callback which is referred to the RTS actions
	 *
	 * @public
	 * @method removePIRCallback
	 */
	@action
	removePIRCallback() {
		this.callback = null;
	}

	/**
	 * @private
	 * @method resetAndUnsubscribeChannels
	 */
	_resetAndUnsubscribeChannels() {
		this.removePIRCallback();
		this._socketActionsRts?.unsubscribeChannels(true, {});
		this._removeReferences();
	}

	/**
	 * Unsubscribes from all channels and terminates the socket
	 *
	 * @public
	 * @method closeRTSConnection
	 */
	closeRTSConnection() {
		this._resetAndUnsubscribeChannels();
	}
}
