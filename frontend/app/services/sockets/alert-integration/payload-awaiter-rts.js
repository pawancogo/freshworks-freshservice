import Service, { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { uuid } from 'freshservice/helpers/uuid';

const CALLBACK_OPT_TYPE = 64;
const CHANNEL_KEY = 'fs_ams_integration_auto_payload'

/**
 * @class SocketsAlertIntegrationPayloadAwaiterRts
 *
 * @description Acts as a RTS socket layer for Payload Awaiter, consuming the instance of SocketActionsRts class
 */
export default class SocketsAlertIntegrationPayloadAwaiterRts extends Service {
	@service currentUser;
	@service currentAccount;

	@tracked isSubscribed = false;

	uniqueId = uuid();
	socketActionsRts = null;

	getTracerIndex() {
		return this.socketActionsRts?.rtsInstance?.traceId;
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
				channelName: CHANNEL_KEY,
				skipSubscription: true,
			},
		];
	}

	generateChannelOptions(messageHandler, callback = () => {}) {
		return [
			CHANNEL_KEY,
			callback,
			{
				opt: CALLBACK_OPT_TYPE,
				messageHandler,
			},
		];
	}

	subscribePayloadAwaiterChannel(messageHandler) {
		if (this.socketActionsRts?.isInited) {
			this.isSubscribed = true;
			this.socketActionsRts.subscribeToChannel(
				...this.generateChannelOptions(messageHandler)
			);
		}
	}

	unSubscribePayloadAwaiterChannel() {
		if (this.socketActionsRts?.isInited) {
			this.isSubscribed = false;
			this.socketActionsRts.unsubscribeChannel(
				...this.generateChannelOptions()
			);
		}
	}
}
