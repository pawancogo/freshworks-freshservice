import AdminItomAlertIntegrationsAdvancedSettingsComponent from "../component";
import { action, set } from '@ember/object';

import { reads } from 'macro-decorators';

export default class AdminItomAlertIntegrationsAdvancedSettingsSliderModalComponent extends AdminItomAlertIntegrationsAdvancedSettingsComponent {
	@reads('integration.isPayloadMappingsAvailable') areEmailPayloadMappingsSaved;
	@reads ('integration.emailSamplePayload.isEmailSamplePayloadFilled') isEmailSamplePayloadFilled;


	get showEmailConfiguration() {
		return this.areEmailPayloadMappingsSaved || this.isEmailSamplePayloadFilled || !this.integration.email;
	}

	@action
	submitAdvanceSettings() {
		this.saveAdvancedSettings.perform(this.args.port);
	}

	@action
	onResetAcknowledgeChange() {
		this.isDirty = true;
		set(this.advancedSettings, 'reset_acknowledge_by', !this.resetAcknowledgeValue)
	}
}
