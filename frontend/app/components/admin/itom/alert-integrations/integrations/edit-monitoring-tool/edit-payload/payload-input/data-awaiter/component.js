import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { safeJsonParse } from 'freshservice/utils/common';
import { PAYLOAD_CONFIG_STATUS } from 'freshservice/constants/ams/integration';

export default class AdminItomAlertIntegrationsDataAwaiterComponent extends Component {
	@service intl;
	@service('sockets.alert-integration.payload-awaiter-rts') payloadAwaiterRts;
	@reads ('args.state') currentState;

  constructor() {
    super(...arguments);
		this.subscribeChannel();
	}

	subscribeChannel() {
		this.payloadAwaiterRts.subscribePayloadAwaiterChannel(
			this.onReceivePayload.bind(this),
			'fs_ams_integration_auto_payload'
		);
	}

	unsubscribeChannel() {
		this.payloadAwaiterRts.unSubscribePayloadAwaiterChannel();
	}

	/**
	 * Determine error state based on the current state
	 *
	 * @returns {boolean} True if the current state is an error state
	 */
	get isError() {
		return (this.args.errorStates || []).includes(this.currentState);
	}

	@action
	onReceivePayload(message) {
		const incomingMessage = safeJsonParse(message?.msg);
		const incomingPayload = safeJsonParse(incomingMessage?.payload);
		const incomingPayloadExtra = safeJsonParse(incomingPayload?.extra);

		const payload = {
			status: +(incomingPayloadExtra?.status || PAYLOAD_CONFIG_STATUS.WAITING),
			payload: safeJsonParse(incomingPayloadExtra?.payload)
		};

		this.args.onMessage(payload, incomingPayload?.object, this.payloadAwaiterRts);
	}

	/**
	 * Retry the socket connection if the user clicks on action button
	 *
	 * @returns {void}
	 */
	@action
	onTryAgain(event) {
		event.preventDefault();
		this.args.onTryAgain();
	}

  willDestroy() {
    super.willDestroy(...arguments);
		this.unsubscribeChannel();
  }
}
