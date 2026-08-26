import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { set, action } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { SAMPLE_EMAIL_PAYLOAD_FORM, PAYLOAD_CONFIG_STATUS, PAYLOAD_CONSUMPTION_MODES } from 'freshservice/constants/ams/integration';

export default class AdminItomAlertIntegrationsEmailIntegrationSamplePayloadComponent extends Component {
  @service intl;
	@service store;

  @tracked formSchema = {};
	@tracked autoPayload;
	@tracked manualPayload;
	@tracked payloadKey;

	@reads ('args.model.payloadConfigurationState') currentPayloadState;

  constructor() {
    super(...arguments);
    this.createEmailSamplePayload();
  }

	createEmailSamplePayload() {
		this.formSchema = SAMPLE_EMAIL_PAYLOAD_FORM(this.intl);
		this.autoPayload = this.store.createFragment('fragments/alert-integration/email-sample-payload', this.args.model.pendingPayload);

		if (this.args.model.step === 1) {
			this.manualPayload = this.store.createFragment('fragments/alert-integration/email-sample-payload'); // blank payload for step 1
			this.payloadKey = 'emailSamplePayload';
		} else {
			const emailPayload = deepCloneNestedObject(this.args.model.emailSamplePayload);
			this.manualPayload = this.store.createFragment('fragments/alert-integration/email-sample-payload', emailPayload);

			if (this.args.model.payloadConfigurationState === PAYLOAD_CONFIG_STATUS.SAVED) {
				this.autoPayload = this.store.createFragment('fragments/alert-integration/email-sample-payload', emailPayload);
			}

			this.payloadKey = 'unsavedEmailPayload';
		}
		set(this.args.model, this.payloadKey, this.autoPayload);
	}

	/**
	 * Returns if message received is valid for email
	 * @param {object} message Message received from the socket {from, subject, body_text, body_html}
	 * @param {string} id Id of the message
	 *
	 * @returns {boolean} true if the message is valid
	 */
	@action
	isMessageValid(message, id) {
		if (this.args.model.id !== id || message.status === PAYLOAD_CONFIG_STATUS.WAITING) {
			return false;
		}
		return true;
	}

	@task(function* (rts) {
		const response = yield this.args.model.fetchPayloadConfigState();
		const pendingPayload = response?.integration?.pending_payload || {};
		const { from = '', subject = '', body_text: bodyText = '', body_html: bodyHtml = '' } = pendingPayload;
		this.autoPayload.setProperties({ from, subject, bodyText, bodyHtml });
		set(this.args.model, this.payloadKey, this.autoPayload);
		rts.unSubscribePayloadAwaiterChannel();
	}).drop() fetchUpdatedPayloadState;

	/**
	 * Receives the message from the socket and updates the payload and emailSamplePayload
	 *
	 * @param {object} message Message received from the socket
	 *
	 * @returns {void}
	 */
	@action
	onMessage(message, id, rts) {
		if (this.isMessageValid(message, id)) {
			this.fetchUpdatedPayloadState.perform(rts);
		}
	}

	/**
	 * Resets the currentPayloadState to waiting to listen for payload again
	 *
	 * @returns {void}
	 */
	@action
	onTryAgain() {
		this.args.model.updatePayloadConfigurationState({
			payload_configuration_state: PAYLOAD_CONFIG_STATUS.WAITING,
			pending_payload: {}
		});
		set(this.args.model, this.payloadKey, this.autoPayload);
		this.autoPayload = this.store.createFragment('fragments/alert-integration/email-sample-payload');
	}

	/**
	 * Called when mode is changed to auto or manual
	 *
	 * @param {string} mode either auto or manual
	 *
	 * @returns {void}
	 */
	@action
	onModeChange(mode) {
		if (this.args.mode === mode) {
			return;
		}
		this.args.onModeChange(mode);

		const payload = mode === PAYLOAD_CONSUMPTION_MODES.AUTO ? this.autoPayload : this.manualPayload;
		set(this.args.model, this.payloadKey, payload);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.args.onModeChange(PAYLOAD_CONSUMPTION_MODES.AUTO);
	}
}
