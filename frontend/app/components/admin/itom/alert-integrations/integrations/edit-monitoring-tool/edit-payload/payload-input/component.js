import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { PAYLOAD_CONFIG_STATUS, PAYLOAD_CONSUMPTION_MODES } from 'freshservice/constants/ams/integration';

export default class AdminItomAlertIntegrationsPayloadInputComponent extends Component {
	@service intl;

	@reads ('args.state') currentState;
	@reads ('args.mode') mode;
	@reads ('args.options')	options;
	@reads ('args.isSocketReady') isSocketReady;

	/**
	 * Checks if try again button should be enabled to receive payload again
	 *
	 * @returns {boolean} true if try again button should be enabled
	 */
	get isTryAgainEnabled() {
		return (this.mode === PAYLOAD_CONSUMPTION_MODES.AUTO && [PAYLOAD_CONFIG_STATUS.RECEIVED, PAYLOAD_CONFIG_STATUS.SAVED].includes(this.currentState));
	}

	/**
	 * Returns the default labels for the component, overrides when passed as options
	 *
	 * @returns {object} default labels for the component
	 */
	get labels() {
		return {
			title: this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.configure_title'),
			autoOptionLabel: this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.payload_input.receive_monitoring_tool'),
			manualOptionLabel: this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.payload_input.enter_manually'),
			retryNewPayloadLabel: this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.payload_input.receive_payload_again'),
			retryActionBtnLabel: this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.payload_input.try_checking_again'),
			helpText: this.intl.t('fs.ams.admin.alert_integration.custom_alert_payload.payload_input.input_payload_help_text'),
			...(this.options || {})
		};
	}

	/**
	 * Returns if the actual children of the component are ready to be rendered
	 *
	 * @returns {boolean} true if the children is ready to be rendered
	 */
	get isPayloadReady() {
		return [PAYLOAD_CONFIG_STATUS.SAVING, PAYLOAD_CONFIG_STATUS.RECEIVED, PAYLOAD_CONFIG_STATUS.SAVED].includes(this.currentState) || this.mode === PAYLOAD_CONSUMPTION_MODES.MANUAL;
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.args.onModeChange(PAYLOAD_CONSUMPTION_MODES.AUTO);
	}
}
