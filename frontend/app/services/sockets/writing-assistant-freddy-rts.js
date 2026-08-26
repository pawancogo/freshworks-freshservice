import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { uuid } from 'freshservice/helpers/uuid';

const CALLBACK_OPT_TYPE = 64;
const CHANNEL_KEY = 'fs_writing_assistant'

/**
 * @class SocketsWritingAssistantFreddyRts
 *
 * @description Acts as a RTS socket layer for Writing Assistant Freddy, consuming the instance of SocketActionsRts class
 */
export default class SocketsWritingAssistantFreddyRts extends Service {
	@service currentUser;
	@service currentAccount;

	@tracked isSubscribed = false;

	uniqueId = uuid();
	socketActionsRts = null;

	getTracerIndex() {
		return this.socketActionsRts?.rtsInstance?.traceId;
	}

	getChannelName() {
		return `${CHANNEL_KEY}_${this.currentAccount.id}_${this.currentUser.userId}_${this.uniqueId}`;
	}

	setContext(socketActionRtsInstance) {
		this.socketActionsRts = socketActionRtsInstance;
	}

	removeContext() {
		delete this.socketActionsRts;
	}

	channels() {
		return [
			{
				channelName: this.getChannelName(),
				skipSubscription: true,
			},
		];
	}

	generateChannelOptions(callback, channelKey, messageHandler) {
		return [
			this.getChannelName(channelKey),
			callback,
			{
				opt: CALLBACK_OPT_TYPE,
				messageHandler: messageHandler,
			},
		];
	}

	subscribeFreddyChannel(callback, messageHandler, channelKey) {
		if (this.socketActionsRts?.isInited) {
			this.isSubscribed = true;
			this.socketActionsRts.subscribeToChannel(
				...this.generateChannelOptions(callback, channelKey, messageHandler)
			);
		}
	}

	unSubscribeFreddyChannel(callback, channelKey) {
		if (this.socketActionsRts?.isInited) {
			this.isSubscribed = false;
			this.socketActionsRts.unsubscribeChannel(
				...this.generateChannelOptions(callback, channelKey)
			);
		}
	}
}
