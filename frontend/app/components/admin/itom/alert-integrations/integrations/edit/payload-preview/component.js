
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { reads } from 'macro-decorators';
import { PAYLOAD_MAPPING_NOTIFICATION } from 'freshservice/constants/ams/integration';
import { convertPayloadLabelKeys } from 'freshservice/utils/ams-utils';

export default class AdminItomAlertIntegrationEditPayloadPreview extends Component {
	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service store;

	@tracked editPayloadModalActive = false;
	@tracked formScope = { showErrorMessage: false }

	@reads('args.model.emailSamplePayload.isEmailSamplePayloadFilled') isEmailSamplePayloadAvailable;

	get editSampleEmailTitle() {
		return this.intl.t(
			this.isEmailSamplePayloadAvailable ?
				'fs.ams.admin.alert_integration.email_integration.sample_email_payload.modal_title_edit'
				: 'fs.ams.admin.alert_integration.email_integration.sample_email_payload.modal_title_add');
	}

	get isCustomAlertFieldsEnabled() {
		return this.currentAccount.hasTempFeature('itom_alert_custom_fields');
	}

	@action
	async validateEmailSamplePayload() {
		set(this.formScope, 'showErrorMessage', true);
		const { validations } = await this.args.model.emailSamplePayload.validate();

		if (validations?.isValid) {
			try {
				const response = await this.args.model.updateEmailSample(this.args.model.emailSamplePayload);
				if (this.isCustomAlertFieldsEnabled && this.args.port && response.integration?.payload_labels) {
					this.args.port.postMessage({
						action: 'itom',
						payload: {
							type: PAYLOAD_MAPPING_NOTIFICATION.UPDATE_PAYLOAD_LABELS,
							value: {
								payloadLabels: convertPayloadLabelKeys(response.integration.payload_labels)
							}
						},
					});
				}
				this.closeEditSampleEmailModal(false);
			} catch (error) {
				this.flashMessages.danger(this.intl.t('fs.ams.admin.alert_integration.email_integration.sample_email_payload.save_error'));
			}
		}
	}

	@action
	openEditSampleEmailModal() {
		this.editPayloadModalActive = true;
	}

	@action
	closeEditSampleEmailModal(discard = true) {
		this.editPayloadModalActive = false;
		if (discard && this.args.model.emailSamplePayload.hasDirtyAttributes) {
			this.args.model.emailSamplePayload.rollbackAttributes();
		}
	}

}
