import Service, { inject as service } from '@ember/service';
import { uuid } from 'freshservice/helpers/uuid';
import SocketActionsRts from 'freshservice/Class/socket-actions-rts';

const CHANNEL_KEY = 'fs_pir_template';
const CALLBACK_OPT_TYPE = 64;

/**
 * @class SocketsPirNewTemplateRtsService
 *
 * @description  * Instantiates the RTS socket layer using SocketActionsRts for uploading the PIR template attachment
 * for a new Post-Incident Report (PIR) template.
 * Note: The RTS is expected to take approximately 5 minutes to receive a response or message from the backend.
 * As a result, we are not handling scenarios where the user expects or performs operations within this time window.
 */

const RTS_SOURCE = 'pir_template';
export default class SocketsPirNewTemplate extends Service {
	callback = null;
	_socketActionsRts = null;
	uniqueId = uuid();

	@service currentAccount;
	@service currentUser;

	getTracerIndex() {
		return this._socketActionsRts?.rtsInstance?.traceId;
	}

	getChannelName() {
		return `${CHANNEL_KEY}_${this.currentAccount.id}_${this.currentUser.userId}_${this.uniqueId}`;
	}

	_setupReferences() {
		this._socketActionsRts = new SocketActionsRts(this, RTS_SOURCE);
	}

	_removeReferences() {
		delete this._socketActionsRts;
	}

	get rtsChannels() {
		let channelOption = {
			channelName: this.getChannelName(),
			options: {
				opt: CALLBACK_OPT_TYPE,
				messageHandler: this.autoRefreshMessageHandler.bind(this),
			},
		};
		return channelOption;
	}

	prepareChannelOptions() {
		let channelOptions = [this.rtsChannels];
		return { channelOptions };
	}

	initializeRTSConnection() {
		// Skip new connection, if already inited ?
		if (this._socketActionsRts?.isIniting) {
			return;
		}
		this._setupReferences();
		let { channelOptions } = this.prepareChannelOptions();

		this._socketActionsRts.fetchRTSAccountInfo(channelOptions);
	}

	subscribeChannel(callback) {
		this.callback = callback;
		const channelOptions = [this.rtsChannels];
		this._socketActionsRts.subscribeToChannels(channelOptions);
	}

	autoRefreshMessageHandler(data) {
		const msg = JSON.parse(data.msg);
		this.callback(msg);
	}

	/**
	 * @private
	 * @method resetAndUnsubscribeChannels
	 */
	_resetAndUnsubscribeChannels() {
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
