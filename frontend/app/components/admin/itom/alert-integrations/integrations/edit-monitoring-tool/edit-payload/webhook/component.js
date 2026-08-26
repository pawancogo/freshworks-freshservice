import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { PAYLOAD_MAPPING_NOTIFICATION, PAYLOAD_CONFIG_STATUS, PAYLOAD_CONFIG_ERROR_STATES, PAYLOAD_CONSUMPTION_MODES } from 'freshservice/constants/ams/integration';
import { convertPayloadLabelKeys, generatePayloadLabels } from 'freshservice/utils/ams-utils';
import { jsonStringify } from 'freshservice/utils/common';
import { SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/ams/common';
import { safeJsonParse } from 'freshservice/utils/common';

export default class AdminItomAlertIntegrationEditWebhookPayload extends Component {
	@service intl;
	@service flashMessages;
	@service store;

	@tracked isPayloadChangeConfirmationOpen = false;

	supportArticleLink = SUPPORT_ARTICLE_LINKS.INTEGRATION;

	constructor() {
		super(...arguments);
		this.initializePayload.perform();
	}

	@task(function* () {
		const currentState = this.args.model.payloadConfigurationState;
		if (this.args.model.step !== 1 && currentState === PAYLOAD_CONFIG_STATUS.WAITING) {
			yield this.args.model.fetchPayloadConfigState();
		}
	}).drop() initializePayload;

	isPayloadKeysModified(oldPayload, newPayload) {
		return Object.keys(oldPayload).some(
			key => !(key in newPayload)
		);
	}

	get isSaveDisabled() {
		if (this.args.mode === PAYLOAD_CONSUMPTION_MODES.AUTO
			&& [PAYLOAD_CONFIG_STATUS.WAITING, ...PAYLOAD_CONFIG_ERROR_STATES].includes(this.args.model.payloadConfigurationState)) {
			return true;
		}
		return (this.args.model.validations.attrs.webhookSamplePayload && !this.args.model.validations.attrs.webhookSamplePayload.isValid);
	}

	savePayload() {
		const parsedPayload = safeJsonParse(this.args.model.webhookSamplePayload);
		set(this.args.model, 'payload', parsedPayload);
		this.store.pushPayload({
			integration: {
				id: this.args.model.id,
				pending_payload: {},
			}
		});

		this.args.model.updatePayloadConfigurationState({
			payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED,
		});

		let payloadLabels = generatePayloadLabels(parsedPayload);
		payloadLabels = convertPayloadLabelKeys(payloadLabels);
		set(this.args.model, 'payloadLabels', payloadLabels);

		this.args.port.postMessage({
			action: 'itom',
			payload: {
				type: PAYLOAD_MAPPING_NOTIFICATION.UPDATE_PAYLOAD_LABELS,
				value: { payloadLabels }
			},
		});
	}

	@action
	async uploadPayload() {
		if (this.args.model.validations.attrs.webhookSamplePayload && this.args.model.validations.attrs.webhookSamplePayload.isValid) {
			const parsedPayload = safeJsonParse(this.args.model.webhookSamplePayload);
			const previousPayloadLabels = generatePayloadLabels(this.args.model.payload);
			const newPayloadLabels = generatePayloadLabels(parsedPayload);
			if (this.isPayloadKeysModified(previousPayloadLabels, newPayloadLabels)) {
				set(this, 'isPayloadChangeConfirmationOpen', true);
			} else {
				this.savePayload();
				this.closeEditModal();
			}
		}
	}

	@action
	closeEditModal(discardChanges = false) {
		if (discardChanges) {
			set(this.args.model, 'webhookSamplePayload', jsonStringify(this.args.model.payload));
		}
		this.args.onCloseEditPayload();
	}

	@action
	confirmPayloadChange() {
		this.closeEditConfirmationModal();
		this.savePayload();
		this.closeEditModal();
	}

	@action
	closeEditConfirmationModal() {
		set(this, 'isPayloadChangeConfirmationOpen', false);
	}
}
