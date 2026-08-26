import Service, { inject as service } from '@ember/service';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';
import { isPresent } from '@ember/utils';

/**
 * @class SocketsTicketDetailsModalRtsService
 *
 * @description Instantiates the RTS socket layer using SocketActionsRts for Tickets Details - Ticket Summary
 */
export default class SocketsTicketDetailsModalRtsService extends Service {
	ticketDisplayId;
	_socketActionsRts = null;

	@service currentAccount;
	@service('sockets.ticket-details-freddy-rts') _freddyRts;
	@service('sockets.ticket-details-rts') _ticketDetailsRts;

	get areChannelsSubscribed() {
		return this._socketActionsRts?.areChannelsSubscribed;
	}

	get isIniting() {
		return this._socketActionsRts?.isIniting;
	}
	
	get isInited() {
		return this._socketActionsRts?.isInited;
	}
	
	// options = {skipAutoRefresh, reuseInstanceIfExisting}
	initializeRTSConnection(ticketDisplayId, options = {}) {
		// Skip new connection, if already inited ?
		if (options?.reuseInstanceIfExisting && this.isIniting) {
				return;
		}

		this._setupReferences();
		let { channelOptions, extras } = this.prepareInitialChannelOptions(ticketDisplayId);

		this._socketActionsRts.fetchRTSAccountInfo(channelOptions, extras);
	}

	prepareInitialChannelOptions(ticketDisplayId) {
		let channelOptions, extras;
		this.ticketDisplayId = ticketDisplayId;
		if (isPresent(ticketDisplayId)) {
			channelOptions = [ ...this._freddyChannels()];
		}

		return { channelOptions, extras };
	}

	_freddyChannels() {
		if (this.currentAccount.isFreddyCopilotEnabled) {
			return this._freddyRts.channels(this.ticketDisplayId);
		}
		return [];
	}

	_setupReferences() {
		this._socketActionsRts = new SocketActionsRts(this, 'ticket_details');
		this._freddyRts.setContext(this._socketActionsRts);
	}

	/**
	 * @private
	 * @method resetAndUnsubscribeChannels
	 */
	_resetAndUnsubscribeChannels(shouldCloseSocket /*, callbacks */) {
		this._socketActionsRts?.unsubscribeChannels(shouldCloseSocket, {});
		delete this._socketActionsRts;
		this._freddyRts.removeContext();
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

	resetFreddyRtsInstance() {
		this._freddyRts.setContext(this._ticketDetailsRts.socketActionsRts);
		this._freddyRts.setTicketDisplayId(this._ticketDetailsRts.ticketDisplayId)
	}
}
