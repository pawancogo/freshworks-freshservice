import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { set, action } from '@ember/object';
import { isArray } from '@ember/array';
import { task } from 'ember-concurrency';
import { validator, buildValidations } from 'ember-cp-validations';
import { reads } from 'macro-decorators';
import { jsonStringify } from 'freshservice/utils/common';
import { PAYLOAD_CONFIG_STATUS, PAYLOAD_CONFIG_ERROR_STATES, PAYLOAD_CONSUMPTION_MODES } from 'freshservice/constants/ams/integration';


export default class AdminItomAlertIntegrationsWebhookIntegrationComponent extends Component {
	// initialize with showErrorMessage false for both modes
	@tracked manualFormScope = { showErrorMessage: false };
	@tracked autoFormScope = { showErrorMessage: false };

	@reads ('args.model.payloadConfigurationState') currentState;
	@reads ('args.labels', {}) labels;

	@service intl;
	@service store;

	tempPayload = ''; // temporary storage to hold the value when user switches between auto and manual mode
	errorStates = PAYLOAD_CONFIG_ERROR_STATES;

  constructor() {
		super(...arguments);
		this.createWebhookSamplePayload();
	}

	get options() {
		return {
			manualOptionLabel: this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.webhook.enter_json_payload_manual'),
			...this.labels
		}
	}

	get isSaveProgress() {
		return this.currentState === PAYLOAD_CONFIG_STATUS.SAVING;
	}

	/**
	 * Creates the webhookSamplePayload from payload if available and adds validations
	 *
	 * @returns {void}
	 */
	createWebhookSamplePayload() {
		this.tempPayload = this.args.model.step === 2 ? jsonStringify(this.args.model.payload, null, 2) : '';
		let webhookSamplePayload = this.args.model.payload ? jsonStringify(this.args.model.payload, null, 2) : '';

		if (this.args.model.payloadConfigurationState === PAYLOAD_CONFIG_STATUS.RECEIVED) {
			webhookSamplePayload = jsonStringify(this.args.model.pendingPayload, null, 2);
		}

		if (this.args.model.webhookSamplePayload === undefined) {
			// Push the changes to the store so that rollbackAttributes works as expected
			this.store.push({
				data: {
					id: this.args.model.id,
					type: 'integration',
					attributes: {
						webhookSamplePayload,
					}
				}
			});

			const validations = buildValidations({
				webhookSamplePayload: [
					validator('presence', { presence: true }),
					validator(this.validateJson, { currentContext: this })
				]
			});
			this.args.model.reopen(validations);
		} else {
			set(this.args.model, 'webhookSamplePayload', webhookSamplePayload);
		}
	}

	/**
	 * Returns the description based on the current state
	 *
	 * @returns {string} Description to be displayed
	 */
	get description() {
		switch (this.currentState) {
			case PAYLOAD_CONFIG_STATUS.BAD_REQUEST:
				return this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.webhook.ensure_valid_json');
			case PAYLOAD_CONFIG_STATUS.UNAUTHORIZED:
				return this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.webhook.ensure_header');
			default:
				return this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.webhook.send_sample_payload');
		}
	}

	/**
	 * Returns the current form scope based on the mode
	 *
	 * @returns {object} Current form scope
	 */
	get currentFormScope() {
		return this.args.mode === PAYLOAD_CONSUMPTION_MODES.AUTO ? this.autoFormScope : this.manualFormScope;
	}

	/**
	 * Validates the JSON payload
	 *
	 * @param {string} value Value to validate
	 * @param {object} options Validator options that were defined in the model
	 *
	 * @returns {string|boolean} Returns the error message if the value is invalid, else returns true
	 */
	validateJson(value, options) {
		const self = options.currentContext;
		try {
			let payload = JSON.parse(value);
			if (isArray(payload)) {
				return self.intl.t('fs.ams.admin.integration.validation.array_not_allowed');
			} else if (Object.keys(payload).length === 0) {
				return self.intl.t('fs.validation.invalid_json');
			}
		} catch (_) {
			if (value.trim() !== '') {
				return self.intl.t('fs.validation.invalid_json');
			}
			return false;
		}
		return true;
	}

	@task(function* (rts) {
		const response = yield this.args.model.fetchPayloadConfigState();
		const pendingPayload = response?.integration?.pending_payload || {};
		if (this.errorStates.includes(response?.integration?.payload_configuration_state)) {
			set(this.args.model, 'webhookSamplePayload', '{}');
		} else {
			set(this.args.model, 'webhookSamplePayload', jsonStringify(pendingPayload, null, 2));
			rts.unSubscribePayloadAwaiterChannel();
		}
	}).drop() fetchUpdatedPayloadState;

	/**
	 * Validates if the message is valid or invalid based on the status and updates the payloadConfigurationState
	 *
	 * @param {object} message Message object received from socket. Contains status and payload
	 *
	 * @returns {void}
	 */
	isMessageValid(message, id) {
		if (this.args.model.id !== id
				|| PAYLOAD_CONFIG_ERROR_STATES.includes(this.args.model.payloadConfigurationState)
				|| message.status === PAYLOAD_CONFIG_STATUS.WAITING) {
			return false;
		}
		return true;
	}

	/**
	 * Sets form scope to show error message based on the current mode
	 *
	 * @returns {void}
	 */
	showErrorMessage() {
		if (!this.currentFormScope.showErrorMessage) {
			set(this.currentFormScope, 'showErrorMessage', true);
		}
	}

	/**
	 * Receives the message from the socket and updates the payload and webhookSamplePayload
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
	 * Handles updating the model as user changes in textarea
	 *
	 * @param {object} model Model to update
	 * @param {string} key Key on the model to update
	 * @param {string} value Current value in the textarea
	 *
	 * @returns {void}
	 */
	@action
	onUpdate(model, key, value) {
		this.args.onPayloadChange(value);
		this.showErrorMessage();
		set(model, key, value);
	}

	/**
	 * Resets the payloadConfigurationState to waiting to listen for payload again
	 *
	 * @returns {void}
	 */
	@action
	onTryAgain() {
		this.args.model.updatePayloadConfigurationState({
			payload_configuration_state: PAYLOAD_CONFIG_STATUS.WAITING,
			pending_payload: {}
		});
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
		const tempPayload = this.tempPayload;
		this.tempPayload = this.args.model.webhookSamplePayload;
		this.args.model.webhookSamplePayload = tempPayload;
		this.args.onPayloadChange(tempPayload);
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.args.onModeChange(PAYLOAD_CONSUMPTION_MODES.AUTO);
	}
}
