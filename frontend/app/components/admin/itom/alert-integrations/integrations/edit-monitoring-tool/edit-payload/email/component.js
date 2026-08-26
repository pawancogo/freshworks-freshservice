import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { PAYLOAD_MAPPING_NOTIFICATION, PAYLOAD_CONFIG_STATUS, PAYLOAD_CONFIG_ERROR_STATES, PAYLOAD_CONSUMPTION_MODES } from 'freshservice/constants/ams/integration';
import { convertPayloadLabelKeys, generatePayloadLabels } from 'freshservice/utils/ams-utils';

export default class AdminItomAlertIntegrationEditPayloadPreview extends Component {
	@service intl;
	@service flashMessages;
	@service store;

	@tracked formScope = { showErrorMessage: false };

	constructor() {
		super(...arguments);
		this.initializePayload.perform();
	}

	@task(function* () {
		const currentState = this.args.model.payloadConfigurationState;
		if (currentState === PAYLOAD_CONFIG_STATUS.WAITING) {
			yield this.args.model.fetchPayloadConfigState();
		}
	}).drop() initializePayload;

	@action
	async validateEmailSamplePayload() {
		set(this.formScope, 'showErrorMessage', true);
		const { validations } = await this.args.model.unsavedEmailPayload.validate();

		if (validations?.isValid) {
			set(this.args.model, 'emailSamplePayload', this.args.model.unsavedEmailPayload);
			this.store.pushPayload({
				integration: {
					id: this.args.model.id,
					pending_payload: {},
				}
			});
			this.args.model.updatePayloadConfigurationState({
				payload_configuration_state: PAYLOAD_CONFIG_STATUS.SAVED,
			});
			const payloadLabels = generatePayloadLabels(this.args.model.emailSamplePayload.toJSON());
			if (this.args.port && payloadLabels) {
				this.args.port.postMessage({
					action: 'itom',
					payload: {
						type: PAYLOAD_MAPPING_NOTIFICATION.UPDATE_PAYLOAD_LABELS,
						value: {
							payloadLabels: convertPayloadLabelKeys(payloadLabels)
						}
					},
				});
			}
			this.closeEditSampleEmailModal(false);
		}
	}

	@action
	closeEditSampleEmailModal(discard = true) {
		this.args.closeEditPayload();
		if (discard && this.args.model.unsavedEmailPayload.hasDirtyAttributes) {
			this.args.model.unsavedEmailPayload.rollbackAttributes();
		}
	}

	get isSaveDisabled() {
		return (this.initializePayload.isRunning
				|| (this.args.mode === PAYLOAD_CONSUMPTION_MODES.AUTO
					&& [...PAYLOAD_CONFIG_ERROR_STATES, PAYLOAD_CONFIG_STATUS.WAITING].includes(this.args.model.payloadConfigurationState)));
	}
}
