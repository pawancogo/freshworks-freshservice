import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { getStickyTopOffset } from 'freshservice/utils/common';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { safeJsonParse } from 'freshservice/utils/common';
import { INTEGRATION_STATES, PAYLOAD_MAPPING_NOTIFICATION, CUSTOM_SOURCE_NAMES, PAYLOAD_CONFIG_ERROR_STATES, PAYLOAD_CONFIG_STATUS, PAYLOAD_CONSUMPTION_MODES } from 'freshservice/constants/ams/integration';

export default class AdminItomAlertIntegrationsIntegrationsIntegrationsEditMonitoringTool extends Component {
	@service intl;
	@service router;
	@service store;
	@service flashMessages;
	@service('alert-integration') integrationService;
	@service('sockets.alert-integration.integration-details-rts') integrationDetailsRts;

	@reads('integrationDetailsRts.socketActionsRts.isConnected') isSocketReady;
	@reads ('args.model.emailSamplePayload.isEmailSamplePayloadFilled') isEmailSamplePayloadFilled;

	@tracked payloadConsumptionMode = PAYLOAD_CONSUMPTION_MODES.AUTO;
	@tracked sampleEmailFormScope = { showErrorMessage: false };
	@tracked isMapEmailContentEnabled = false;
	@tracked source = null;
	@tracked isAdvancedSettingsOpen = false;
	@tracked customPayloadMappingPort = null;
	@tracked isPayloadDirty = false;
	@tracked isCustomPayloadMappingDirty = false;
	@tracked showUnsavedChangesWarning = true;

	constructor() {
		super(...arguments);
		this.isMapEmailContentEnabled = this.args.model.email && this.args.model.step === 1 && !this.isPayloadConfigSaved;
		this.source = this.integrationService.alertsSourcesList.findBy('id', this.args.model.sourceId.toString());
		this.setupEvents();
	}

	@action
	beforeUnloadListener() {
		this.cleanupEvents();
	}

	/**
	 * Determines if the integration is out-of-the-box (OOTB) Monitoring Tool.
	 * An integration is considered OOTB if it does not have a custom email
	 * and its source is not a webhook.
	 * Example: Amazon CloudWatch, Datadog, NewRelic, etc.
	 *
	 * @returns {boolean} true if the integration is OOTB, false otherwise
	 */
	get isOOTB() {
		return !this.args.model.email && this.source.name !== CUSTOM_SOURCE_NAMES.webhook;
	}

	get isPayloadConfigSaved() {
		return this.args.model?.payloadConfigurationState === PAYLOAD_CONFIG_STATUS.SAVED;
	}

	get breadcrumbs() {
    let items = [
			{
			  title: this.intl.t("fs.ams.admin.alert_integration.title"),
			  testId: this.intl.t("fs.ams.admin.alert_integration.title"),
			  linkToPjax: {
					transitionTo: {
						name: EMBER_ROUTES.alert_integration.index.name
					},
			  },
			},
			{
				title: this.args.model.name,
				testId: 'integration-title'
			}
		];
		return items;
	}

	get headerTopBarHeightVar() {
		return `--header-top-height: ${getStickyTopOffset()}px;`;
	}

	@task(function* () {
		const isMetaValid = yield this.integrationService.doValidations(this.args.model, true);

		if (this.args.model.email) {
			let isEmailPayloadValid = true;
			// setting showErrorMessage property to true to show the error message if any validation fails
			set(this.sampleEmailFormScope, 'showErrorMessage', true);

			if (this.isMapEmailContentEnabled) {
				// Perform validation on email sample payload
				const samplePayloadValidations = yield this.args.model.emailSamplePayload.validate();
				isEmailPayloadValid = samplePayloadValidations.validations?.isValid;
			}
			return isMetaValid && isEmailPayloadValid;
		}

		return isMetaValid;
	}).drop() validate;

	/**
	 * Determines if the "Next" button should be shown based on the current step and email mapping status.
	 * - Webhook: Always show "Next" on step=1.
	 * - Email: Show "Next" on step=1 only if email mapping is enabled.
	 *
	 * @returns {boolean} true if the "Next" button should be shown
	 */
	get isNextButton() {
		return this.args.model.step === 1 && (!this.args.model.email || this.isMapEmailContentEnabled);
	}

	/**
	 * Determines if the "Next" button should be enabled based on various conditions:
	 * - If email integration and email mapping is enabled:
	 *   - For AUTO mode: Enable if payload config state is RECEIVED with valid sample payload, or not in WAITING/error states.
	 *   - For MANUAL mode: Always enable.
	 * - If email integration without mapping on step=1:
	 *   - Enable if in AUTO mode with RECEIVED state and valid webhook sample payload.
	 *   - Disable if in AUTO mode and in WAITING/error states.
	 *   - Otherwise, enable if webhook sample payload is valid and either payload is dirty or model has dirty attributes.
	 * - If not email integration: Enable if model has dirty attributes.
	 *
	 * @returns {boolean} true if the "Next" button should be enabled
	 */
	/**
	 * Determines if the "Next" button should be enabled based on various conditions:
	 * - Email integrations with mapping enabled
	 * - Webhook integrations on step 1
	 * - General integrations with dirty attributes
	 *
	 * @returns {boolean} true if the "Next" button should be enabled
	 */
	get isNextEnabled() {
		// Email integration with content mapping enabled
		if (this.args.model.email && this.isMapEmailContentEnabled) {
			return this._isEmailMappingNextEnabled();
		}

		// Webhook integration on step 1
		if (!this.args.model.email && this.args.model.step === 1) {
			return this._isWebhookNextEnabled();
		}

		// Default case: enable if model has changes
		return this.args.model.hasDirtyAttributes;
	}

	/**
	 * Checks if Next button should be enabled for email integrations with mapping
	 * @private
	 */
	_isEmailMappingNextEnabled() {
		// Manual mode: always enabled
		if (this.payloadConsumptionMode === PAYLOAD_CONSUMPTION_MODES.MANUAL) {
			return true;
		}

		// Auto mode: check payload state and validation
		const isWaitingOrError = [
			PAYLOAD_CONFIG_STATUS.WAITING,
			...PAYLOAD_CONFIG_ERROR_STATES
		].includes(this.args.model.payloadConfigurationState);

		const isReceivedAndValid =
			this.args.model.payloadConfigurationState === PAYLOAD_CONFIG_STATUS.RECEIVED &&
			this.args.model.emailSamplePayload.validations.isValid;

		return isReceivedAndValid || !isWaitingOrError;
	}

	/**
	 * Checks if Next button should be enabled for webhook integrations
	 * @private
	 */
	_isWebhookNextEnabled() {
		const hasValidWebhookPayload = this.args.model.validations.attrs.webhookSamplePayload.isValid;

		// Auto mode with received status: enable if webhook payload is valid
		if (this.payloadConsumptionMode === PAYLOAD_CONSUMPTION_MODES.AUTO &&
			this.args.model.payloadConfigurationState === PAYLOAD_CONFIG_STATUS.RECEIVED) {
			return hasValidWebhookPayload;
		}

		// Auto mode in waiting/error state: disable
		if (this.payloadConsumptionMode === PAYLOAD_CONSUMPTION_MODES.AUTO) {
			const isWaitingOrError = [
				PAYLOAD_CONFIG_STATUS.WAITING,
				...PAYLOAD_CONFIG_ERROR_STATES
			].includes(this.args.model.payloadConfigurationState);

			if (isWaitingOrError) {
				return false;
			}
		}

		// Manual mode or other cases: enable if payload is valid and there are changes
		return hasValidWebhookPayload && (this.isPayloadDirty || this.args.model.hasDirtyAttributes);
	}

	get isSaveEnabled() {
		return this.args.model.hasDirtyAttributes || this.isCustomPayloadMappingDirty;
	}

	@task(function* () {
		const isValid = yield this.validate.perform()

		if (isValid) {
			if (this.args.model.email && this.isMapEmailContentEnabled && !this.isPayloadConfigSaved) {
				this.args.model.payloadConfigurationState = PAYLOAD_CONFIG_STATUS.SAVING;
			}

			if (this.args.model.state === INTEGRATION_STATES.DRAFT) {
				this.args.model.state = INTEGRATION_STATES.ENABLED;
			}

			if (this.args.model.step !== 1) {
				// send to react and check for validation
				this.customPayloadMappingPort.postMessage({
					action: 'itom',
					payload: { type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS },
				});
			} else {
				yield this.confirmSave.perform(false);
			}
		}
	}).drop() onSave;

	@task(function* () {
		const isValid = yield this.validate.perform();

		if (isValid) {
			const isWebhookConfigSave = !this.args.model.email && this.args.model.step === 1 && !this.isPayloadConfigSaved;
			const isEligibleForMapping = this.isMapEmailContentEnabled || !this.args.model.email;

			if (!this.args.model.email || (this.args.model.email && this.isMapEmailContentEnabled)) {
				this.args.model.payloadConfigurationState = PAYLOAD_CONFIG_STATUS.SAVING;
				
				// TODO: Remove this when merging auto payload edit PR https://github.com/freshdesk/itildesk/pull/34387
				if (isEligibleForMapping && Object.keys(this.args.model.pendingPayload).length > 0) {
					set(this.args.model, 'pendingPayload', {});
				}
			}
			if (!this.args.model.email) {
				this.args.model.payload = safeJsonParse(this.args.model.webhookSamplePayload);
				delete this.args.model.webhookSamplePayload;
			}

			if (isEligibleForMapping) {
				this.args.model.pendingPayload = {};
			}

			yield this.args.model.save({
				adapterOptions: {
					isEmail: this.args.model.email,
					isEligibleForMapping,
				}
			})
			.then(() => this.afterSave(isWebhookConfigSave, isEligibleForMapping))
			.catch(this.onError);
		}
	}).drop() onNext;

	afterSave(isWebhookConfigSave = false, isEligibleForMapping = false) {
		const serviceId = this.router.currentRoute.queryParams?.service_id;
		this.flashMessages.success(this.intl.t('fs.ams.admin.alert_integration.status_texts.update_success'));
		const isTransitionToMapping = (!this.args.model.email && isEligibleForMapping) || (this.args.model.email && this.isMapEmailContentEnabled && isEligibleForMapping);
		if (!isTransitionToMapping && !isWebhookConfigSave) {
			this.showUnsavedChangesWarning = false;
			if (serviceId) {
				this.router.transitionTo(EMBER_ROUTES.services.show.alert_configurations.name, serviceId);
			} else {
				this.navigateToIntegrationsList();
			}
		}
	}

	@action
	navigateToIntegrationsList() {
		this.router.transitionTo(EMBER_ROUTES.alert_integration.index.name);
	}

	@action
	onError(error) {
		if (error.errors[0]?.code === 'ams_name_already_taken') {
			this.flashMessages.danger(this.intl.t('fs.ams.admin.alert_integration.status_texts.name_already_taken', { integration_name: this.args.model.name }));
		}
		else {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	@task(function* (isWebhookConfigSave) {
		yield this.args.model.save({
			adapterOptions: {
				isEmail: this.args.model.email
			}
		})
			.then(() => {
				this.afterSave(isWebhookConfigSave);
			})
			.catch(this.onError);
	}).drop() confirmSave;

	/**
	 * Handles the notification received from the custom payload mapping port from React.
	 * This is to manage the communication between the Ember component and the React component for custom payload mapping.
	 * Initially, React "connects" to the Ember component through a port, and then sends notifications for dirty (to enable/disable save)
	 *  and validation status (to save the payload mappings).
	 *
	 * @param {object} notification - contains value and type
	 */
	@action
	onReceiveNotification(notification) {
		if (this.isDestroying || this.isDestroyed) {
			return;
		}
		switch (notification.type) {
			case PAYLOAD_MAPPING_NOTIFICATION.CONNECT:
				set(this, 'customPayloadMappingPort', notification.value);
				break;
			case PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY:
				set(this, 'isCustomPayloadMappingDirty', notification.value.isDirty);
				break;
			case PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS:
				if (notification.value.isValid) {
					set(this.args.model, 'customPayloadMappings', notification.value.payloadMappings);
					set(this.args.model, 'severityMappings', notification.value.severityMappings);
					set(this.args.model, 'alertAggregationFields', notification.value.alertAggregationFields);
					this.confirmSave.perform(false);
				}
				break;
			case PAYLOAD_MAPPING_NOTIFICATION.OPEN_ADVANCED_SETTINGS:
				this.toggleAdvancedSettingsModal();
				break;
			default:
				break;
		}
	}

	cleanupEvents() {
		try {
			this.integrationDetailsRts.closeRTSConnection(true);
			this.router.off('routeWillChange', this.beforeUnloadListener);
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
		} catch(error) {
			/* eslint-disable no-console */
			console.error("Destroy RTS ERROR:", error.message);
		}
	}

	setupEvents() {
		this.integrationDetailsRts.initializeRTSConnection();
		window.addEventListener('beforeunload', this.beforeUnloadListener);
		this.router.on('routeWillChange', this.beforeUnloadListener);
	}

	@action
	toggleEmailMapping() {
		this.isMapEmailContentEnabled = !this.isMapEmailContentEnabled;
		if (!this.isMapEmailContentEnabled) {
			set(this.sampleEmailFormScope, 'showErrorMessage', false);
			const newSamplePayload = this.args.model.email ? this.store.createFragment('fragments/alert-integration/email-sample-payload') : null
			set(this.args.model, 'emailSamplePayload', newSamplePayload);
		}

		const state = this.isMapEmailContentEnabled ? PAYLOAD_CONFIG_STATUS.WAITING : PAYLOAD_CONFIG_STATUS.SAVED;
		if (this.isMapEmailContentEnabled) {
			this.payloadConsumptionMode = PAYLOAD_CONSUMPTION_MODES.AUTO;
		}

		this.args.model.updatePayloadConfigurationState({
			payload_configuration_state: state,
			payload: !this.isMapEmailContentEnabled ? {} : undefined,
			pending_payload: !this.isMapEmailContentEnabled ? {} : undefined
		});
	}

	@action
	onModeChange(mode) {
		set(this, 'payloadConsumptionMode', mode);
	}

	@action
	onPayloadChange() {
		set(this, 'isPayloadDirty', true);
	}

	@action
	toggleAdvancedSettingsModal() {
		this.isAdvancedSettingsOpen = !this.isAdvancedSettingsOpen;
	}

	@action
	isIntegrationDirty() {
		return this.showUnsavedChangesWarning && (this.args.model.hasDirtyAttributes || this.isPayloadDirty || this.isCustomPayloadMappingDirty);
	}
}
