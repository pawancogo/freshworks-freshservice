import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';

import { MODULE_URLS, safeJsonParse } from 'freshservice/utils/common';
import { AMS_UTILS } from 'freshservice/utils/ams-utils';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { INTEGRATION_STATES, CUSTOM_SOURCE_NAMES, PAYLOAD_CONFIG_STATUS, PAYLOAD_CONFIG_ERROR_STATES, PAYLOAD_CONSUMPTION_MODES, PAYLOAD_MAPPING_NOTIFICATION } from 'freshservice/constants/ams/integration';
import { getAttrForLink, getStickyTopOffset } from 'freshservice/utils/common';

export default class AdminItomAlertIntegration extends Component {
	adminHomeUrl = MODULE_URLS.admin_home;
	integrationRoutes = EMBER_ROUTES.alert_integration;
	alertsLinkClass = getAttrForLink('/a/alerts', 'alerts-link semi-bold');
	serviceLinkClass = getAttrForLink('/a/services', 'services-link semi-bold');
  advanceSettingsState = { isAdvancedSettingsOpen: false }
	payloadConfigurationState = PAYLOAD_CONFIG_STATUS.WAITING;

	@service('alert-integration') integrationService;
	@service flashMessages;
	@service intl;
	@service router;
	@service currentAccount;
	@service store;
	@service('sockets.alert-integration.integration-details-rts') integrationDetailsRts;

	@tracked source = null;
	@tracked integration = null;
	@tracked displayName = '';
	@tracked isEmailIntegration = false;
	@tracked isWebhookIntegration = false;
	@tracked sampleEmailFormScope = { showErrorMessage: false };
	@tracked isMapEmailContentEnabled;
	@tracked showEmailAlertMappings;
	@tracked payloadConsumptionMode = PAYLOAD_CONSUMPTION_MODES.AUTO;
	@tracked isPayloadDirty = false;
	@tracked customPayloadMappingPort = null;
	@tracked isCustomPayloadMappingDirty = false;

  @reads ('integration.isPayloadMappingsAvailable') isPayloadMappingsAvailable;
  @reads ('integration.emailSamplePayload.isEmailSamplePayloadFilled') isEmailSamplePayloadFilled;
	@reads ('integrationDetailsRts.socketActionsRts.isConnected') isSocketReady;

    get breadcrumbs() {
        let items = [
			{
			  title: this.intl.t("fs.ams.admin.alert_integration.title"),
			  testId: "alert-integration-title",
			  linkToPjax: {
				transitionTo: {
				  name: this.integrationRoutes.index.name
				},
			  },
			}
		];
        if (!this.loadIntegrations.lastPerformed.isRunning) {
            items.push({
                title: this.displayName,
				testId: 'integration-title'
            });
        }
		return items;
	}

	get isNewEmailPage() {
		return this.isEmailIntegration && this.showEmailAlertMappings;
	}

	get hasServiceAwareness() {
		return this.currentAccount.hasFeature('service_awareness');
	}

	get isCustomAlertFieldsEnabled() {
		return this.currentAccount.hasTempFeature('itom_alert_custom_fields');
	}

	get isAlertAggregationNeeded() {
		if (this.isCustomAlertFieldsEnabled) {
			return this.isEmailIntegration && !this.isMappingEnabled;
		}
		if (this.isWebhookIntegration) {
			return this.isPayloadConfigSaved;
		}
		return this.isWebhookIntegration || this.isEmailIntegration;
	}

	get isMappingEnabled() {
		if (this.isEmailIntegration) {
			return this.showEmailAlertMappings;
		}
		return this.isPayloadConfigSaved;
	}

	get emailDesc() {
		return this.hasServiceAwareness
			? this.intl.t("fs.ams.admin.alert_integration.email_info_with_service", { service_attr: this.serviceLinkClass, alerts_attr: this.alertsLinkClass })
			: this.intl.t("fs.ams.admin.alert_integration.email_info", { alerts_attr: this.alertsLinkClass })
	}

	get hasEmailAlertMappingNotDone() {
		return this.isEmailIntegration && this.isMapEmailContentEnabled && !this.showEmailAlertMappings;
	}

	get isPayloadConfigSaved() {
		return this.integration?.payloadConfigurationState === PAYLOAD_CONFIG_STATUS.SAVED;
	}

	get headerTopBarHeightVar() {
		return `--header-top-height: ${getStickyTopOffset()}px;`;
	}

	get isAlertAggregationReadOnly() {
		return !this.showEmailAlertMappings && this.isEmailIntegration;
	}

	@task(function* (){
		yield this.integrationService.getIntegrationAndSourceById.perform(this.args.model.id).then(([integration, source]) => {
			this.integration = integration;
			this.source = source;
			this.displayName = this.integration.name;
			this.isEmailIntegration = source.name.toLocaleLowerCase() == CUSTOM_SOURCE_NAMES.email.toLocaleLowerCase();
			this.isWebhookIntegration = source.name.toLocaleLowerCase() == CUSTOM_SOURCE_NAMES.webhook.toLocaleLowerCase();
			if (this.isEmailIntegration) {
				this.showEmailAlertMappings = this.isPayloadMappingsAvailable || (this.isPayloadConfigSaved && this.isEmailSamplePayloadFilled);
			} else {
				this.showEmailAlertMappings = this.isPayloadMappingsAvailable || this.isEmailSamplePayloadFilled;
			}
			this.isMapEmailContentEnabled = this.isEmailIntegration && !this.showEmailAlertMappings && !this.isPayloadConfigSaved;
			this.payloadConfigurationState = this.integration.payloadConfigurationState;
		});
	}).drop() loadIntegrations;

	@task(function* () {
		const isSeverityPresent = this.integration.payloadMappings.severity?.source;
		const isEmailPartialValidation = (this.isEmailIntegration && !isSeverityPresent);
		const isWebhookPartialValidation = this.isWebhookIntegration && !this.isPayloadConfigSaved;
		const isValid = yield this.integrationService.doValidations(this.integration, (isEmailPartialValidation || isWebhookPartialValidation));
		const isEmailValid = this.isEmailIntegration ? (yield this.doEmailValidations()) : true;

		if (isValid && isEmailValid) {
			if (isWebhookPartialValidation || (this.isEmailIntegration && this.isMapEmailContentEnabled && !this.isPayloadConfigSaved)) {
				this.integration.payloadConfigurationState = PAYLOAD_CONFIG_STATUS.SAVING;
			}
			if (isWebhookPartialValidation) {
				this.integration.payload = safeJsonParse(this.integration.webhookSamplePayload);
				delete this.integration.webhookSamplePayload;
			} else if(this.integration.state === INTEGRATION_STATES.DRAFT) {
				this.integration.state = INTEGRATION_STATES.ENABLED;
			}

			if (this.isCustomAlertFieldsEnabled && this.isMappingEnabled) {
				this.customPayloadMappingPort.postMessage({
					action: 'itom',
					payload: { type: PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS },
				});
			} else {
				yield this.confirmSave.perform(isWebhookPartialValidation);
			}
		}
	}).drop() onSave;

	@task(function* (isWebhookPartialValidation) {
		yield this.integration.save({
			adapterOptions: {
				isEmail: this.isEmailIntegration
			}
		})
			.then(() => {
				const serviceId = this.router.currentRoute.queryParams?.service_id;
				this.flashMessages.success(this.intl.t('fs.ams.admin.alert_integration.status_texts.update_success'));
				if (this.hasEmailAlertMappingNotDone) {
					this.showEmailAlertMappings = true;
				} else if (serviceId && !isWebhookPartialValidation) {
					this.args.navigateToServiceDetails(serviceId);
				} else if (!isWebhookPartialValidation) {
					this.args.navigateToIntegrationsList();
				}
			})
			.catch((e) => {
				if (e.errors[0]?.code === 'ams_name_already_taken') {
					this.flashMessages.danger(this.intl.t('fs.ams.admin.alert_integration.status_texts.name_already_taken', { integration_name: this.integration.name }));
				}
				else {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				}
			});
	}).drop() confirmSave;

	constructor() {
		super(...arguments);
		this.loadIntegrations.perform();
		this.initializeRTSConnection();
		this.router.on('routeWillChange', this, this.integrationService.handleTransition);
	}

	@action
	beforeUnloadListener() {
		this.destroyRTS();
	}

	destroyRTS() {
		try {
			this.integrationDetailsRts.closeRTSConnection(true);
			this.router.off('routeWillChange', this.beforeUnloadListener);
			window.removeEventListener('beforeunload', this.beforeUnloadListener);
		} catch(error) {
			/* eslint-disable no-console */
			console.error("Destroy RTS ERROR:", error.message);
		}
	}

	initializeRTSConnection() {
		this.integrationDetailsRts.initializeRTSConnection();

		this.router.on('routeWillChange', this.beforeUnloadListener);
		window.addEventListener('beforeunload', this.beforeUnloadListener);
	}

	/**
	 * This asynchronous function performs a series of email validations and returns a boolean value indicating whether the email is valid.
	 *
	 * The function checks if the emailErrorMap object has any regex or values errors.
	 * If isMapEmailContentEnabled flag is true, it also performs a validation on the email sample payload.
	 *
	 * @returns {boolean} True if all validations are successful, false otherwise.
	 */

	async doEmailValidations() {
		let isSamplePayloadValid = true;
		// setting showErrorMessage property to true to show the error message if any validation fails
		set(this.sampleEmailFormScope, 'showErrorMessage', true);
		const emailErrorMap = this.integration.payloadMappings?.emailErrorMap;
		// Checking if regex has any errors or not
		const isRegexValid = !this.isCustomAlertFieldsEnabled ? Object.values(emailErrorMap['regex'] || []).every(value => !value) : true;
		// Checking if values has any errors or not
		const isValuesValid = !this.isCustomAlertFieldsEnabled ? Object.values(emailErrorMap['values'] || []).every(value => !value) : true;
		if (this.isMapEmailContentEnabled) {
			// Perform validation on email sample payload
			const samplePayloadValdations = await this.integration.emailSamplePayload.validate()
			isSamplePayloadValid = samplePayloadValdations.validations?.isValid;
		}
		return isRegexValid && isValuesValid && isSamplePayloadValid;
	}

	get isSaveEnabled() {
		if (this.isWebhookIntegration && !this.isPayloadConfigSaved) {
			if (this.integration.payloadConfigurationState === PAYLOAD_CONFIG_STATUS.RECEIVED
						&& this.payloadConsumptionMode === PAYLOAD_CONSUMPTION_MODES.AUTO
						&& this.integration.validations.attrs.webhookSamplePayload.isValid) {
				return true;
			}
			if (this.payloadConsumptionMode === PAYLOAD_CONSUMPTION_MODES.AUTO
				&& ([PAYLOAD_CONFIG_STATUS.WAITING, ...PAYLOAD_CONFIG_ERROR_STATES].includes(this.integration.payloadConfigurationState))) {
					return false;
			}
			return this.integration.validations.attrs.webhookSamplePayload.isValid && (this.isPayloadDirty || this.integration.hasDirtyAttributes);
		} else if (this.isCustomAlertFieldsEnabled) {
			return this.integration.hasDirtyAttributes || this.isCustomPayloadMappingDirty;
		} else {
			return this.integration.hasDirtyAttributes;
		}
	}

	/**
	 * Enabled if the email auto payload is enabled and payload config status is received and valid, otherwise it is disabled
	 * Enabled always for manual mode and validation is done after the click
	 *
	 * @returns {boolean} True if the next button is enabled, false otherwise
	 */
	get isNextEnabled() {
		if (this.isEmailIntegration && this.isMapEmailContentEnabled) {
			if (this.payloadConsumptionMode === PAYLOAD_CONSUMPTION_MODES.AUTO) {
				const isWaitingOrErrorState = [PAYLOAD_CONFIG_STATUS.WAITING, ...PAYLOAD_CONFIG_ERROR_STATES].includes(this.integration.payloadConfigurationState);
				const isReceivedAndValid = this.integration.payloadConfigurationState === PAYLOAD_CONFIG_STATUS.RECEIVED && this.integration.emailSamplePayload.validations.isValid;
				return isReceivedAndValid || !isWaitingOrErrorState;
			} else {
				return true;
			}
		}
		return this.integration.hasDirtyAttributes;
	}

	/**
		 * handles the links provided for translations which could not be handled through router transition
		 * directly. Listening to on click event and making router transitions if its needed without having
		 * full page reload.
		 * @param {Object} event
		 */
	@action
	alertIntegrationLinkRouteHandler(event) {
		AMS_UTILS.handleRoutesForAnchorTags.call(this, event, this.args.model.id, this.router.currentRoute.queryParams);
	}

	@action
	toggleEmailMapping() {
		this.isMapEmailContentEnabled = !this.isMapEmailContentEnabled;
		if (!this.isMapEmailContentEnabled) {
			set(this.sampleEmailFormScope, 'showErrorMessage', false);
			const newSamplePayload = this.isEmailIntegration ? this.store.createFragment('fragments/alert-integration/email-sample-payload') : null
			set(this.integration, 'emailSamplePayload', newSamplePayload);
		}
		if (this.isEmailIntegration) {
			const state = this.isMapEmailContentEnabled ? PAYLOAD_CONFIG_STATUS.WAITING : PAYLOAD_CONFIG_STATUS.SAVED;
			if (this.isMapEmailContentEnabled) {
				this.payloadConsumptionMode = PAYLOAD_CONSUMPTION_MODES.AUTO;
			}

			const pendingPayload = this.isMapEmailContentEnabled ? undefined : {};
			this.integration.updatePayloadConfigurationState({
				payload_configuration_state: state,
				payload: pendingPayload,
				pending_payload: pendingPayload
			});
		}
	}

	@action
	onPayloadChange() {
		set(this, 'isPayloadDirty', true);
	}

	@action
	onModeChange(mode) {
		set(this, 'payloadConsumptionMode', mode);
	}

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
		switch (notification.type) {
			case PAYLOAD_MAPPING_NOTIFICATION.CONNECT:
				set(this, 'customPayloadMappingPort', notification.value);
				break;
			case PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_DIRTY:
				set(this, 'isCustomPayloadMappingDirty', notification.value.isDirty);
				break;
			case PAYLOAD_MAPPING_NOTIFICATION.MAPPING_FORM_VALIDATION_STATUS:
				if (notification.value.isValid) {
					set(this.integration, 'customPayloadMappings', notification.value.payloadMappings);
					set(this.integration, 'severityMappings', notification.value.severityMappings);
					set(this.integration, 'alertAggregationFields', notification.value.alertAggregationFields);
					this.confirmSave.perform(false);
				}
				break;
			case PAYLOAD_MAPPING_NOTIFICATION.OPEN_ADVANCED_SETTINGS:
				this.args.navigateToAdvancedSettings(this.integration.id);
				break;
			default:
				break;
		}
	}

	willDestroy() {
		if (this.customPayloadMappingPort) {
			this.customPayloadMappingPort.close();
		}
		super.willDestroy(...arguments);
		this.router.off('routeWillChange', this, this.integrationService.handleTransition);
	}
}
