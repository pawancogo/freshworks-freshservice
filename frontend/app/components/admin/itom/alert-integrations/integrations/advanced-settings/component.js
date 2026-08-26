import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { action, set } from '@ember/object';
import { run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { alias, reads } from 'macro-decorators';
import { APP_NAME } from 'freshservice/constants/app-constants';
import { MODULE_URLS } from 'freshservice/utils/common';
import { REOPEN_TIMINGS } from 'freshservice/constants/ams/integration';
import { PAYLOAD_MAPPING_NOTIFICATION } from 'freshservice/constants/ams/integration';
export default class AdminItomAlertIntegrationsAdvancedSettingsComponent extends Component {

	appName = APP_NAME;
	reopenTimings = REOPEN_TIMINGS(this.intl);
	adminHomeUrl = MODULE_URLS.admin_home;

	@service intl;
	@service flashMessages;
	@service router;
	@service('alert-integration') integrationService;
	@service currentAccount;

	@tracked integration = {};
	@tracked advancedSettings = {};
	@tracked isDirty = false;
	@tracked isReopenIntervalValid = true;
	@tracked isAggregationIntervalValid = true;

	@reads('integration.name') integrationName;

	@alias('advancedSettings.reset_acknowledge_by') resetAcknowledgeValue;
	@alias('advancedSettings.reopen_interval') reopenTimingValue;
	@alias('advancedSettings.aggregation_interval') aggregationInterval;

    get breadcrumbs() {
        let items = [
			{
			  title: this.intl.t("fs.ams.admin.alert_integration.title"),
			  testId: "alert-integration-title",
			  linkTo: {
				route: "admin.itom.alert-integrations",
				models: []
			},
		}
		];
		items.push({
			title: this.integrationName,
			testId: "alert-int-name"
		});
		return items;
	}

	// update selected value
	get selectReopenTiming() {
		const reopenTimingValue = this.reopenTimingValue?.toString();
		return this.reopenTimings.find(({ value }) => value === reopenTimingValue);
	}

	get isSubmitEnabled() {
		return this.isDirty && this.isReopenIntervalValid && this.isAggregationIntervalValid;
	}

	get reopenTimingText() {
		let arrText = this.intl.t('fs.ams.admin.alert_integration.advanced_settings.reopen.reopen_timing_text', { count: "|", app_name: this.appName }).split("|");
		return { prefix: arrText[0], suffix: arrText[1] };
	}

	get aggregationTimingText() {
		let arrText = this.intl.t('fs.ams.admin.alert_integration.advanced_settings.aggregation.aggregation_timing_text', { count: "|" }).split("|");
		return { prefix: arrText[0], suffix: arrText[1] };
	}

	@task(function* () {

		yield this.integrationService.getIntegrationById.perform(this.args.model.id)
			.then(integration => {
				this.integration = integration;
				this.advancedSettings = integration.advanced_settings;
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});

	}).drop() loadAdvancedSettings;

	/**
	 * This task checks if the isDirty flag is false. If it is not dirty, it returns and does nothing.
	 * It updates a property in the advancedSettings object.
	 * Then, it deletes the multiplier property from advancedSettings and assigns the remaining properties to the advanced_settings property of the integration object.
	 * After that, it defines an onSuccess callback function which clears any flash messages, displays a new success message.
	 * And it performs some navigation based on the current route.
	 * If the isReopenIntervalValid and isAggregationIntervalValid flag is true, it saves the integration object, executes the onSuccess callback upon success, and displays an error message if there is an error.
	 */
	@task(function* (port) {
		if (!this.isDirty) {
			return;
		}
		set(this.advancedSettings, 'reopen_interval', this.advancedSettings.reopen_interval * this.advancedSettings.multiplier);
		delete this.advancedSettings.multiplier
		this.integration.advanced_settings = { ...this.advancedSettings }

		let onSuccess = () => {
			this.flashMessages.clearMessages();
			this.flashMessages.success(this.intl.t('fs.ams.admin.alert_integration.advanced_settings.saved'));

			run.later(() => {
				if (this.currentAccount.hasTempFeature('itom_alert_custom_fields') && this.integration.email && port) {
					port.postMessage({
						action: 'itom',
						payload: { type: PAYLOAD_MAPPING_NOTIFICATION.UPDATE_ADVANCED_SETTINGS, value: this.integration.advanced_settings },
					});
				}
				const serviceId = this.router.currentRoute.queryParams?.service_id;
				if (serviceId) {
					this.args.navigateToServiceDetails(serviceId);
				}
				else {
					this.args.navigateOnSuccess();
				}
			}, 100);
		}
		if (this.isReopenIntervalValid && this.isAggregationIntervalValid) {
			yield this.integration.save()
				.then(onSuccess.bind(this))
				.catch(() => {
					this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				})
		}
	}).drop() saveAdvancedSettings;

	constructor() {
		super(...arguments);
		this.loadAdvancedSettings.perform()
	}

	@action
	updateReopenInterval(reopenInterval) {
		if (reopenInterval.validations.isValid) {
			this.onUpdateSettings(reopenInterval);
			set(this, 'isReopenIntervalValid', true);
		} else {
			set(this, 'isReopenIntervalValid', false);
		}
	}

	@action
	updateAggregationInterval(advanceSettingsArgs) {
		if (advanceSettingsArgs.validations.isValid) {
			this.onResetAggregationInterval(advanceSettingsArgs);
			this.isAggregationIntervalValid = true;
		} else {
			this.isAggregationIntervalValid = false;
		}
	}

	@action
	onUpdateSettings(settings) {
		this.isDirty = true;
		set(this.advancedSettings, 'reopen_interval', parseInt(settings.reopen_interval))
		set(this.advancedSettings, 'multiplier', parseInt(settings.multiplier))
	}

	@action
	onResetAcknowledgeChange(event) {
		this.isDirty = true;
		set(this.advancedSettings, 'reset_acknowledge_by', event.target.checked)
	}

	@action
	onResetAggregationInterval(advanceSettings) {
		this.isDirty = true;
		set(this.advancedSettings, 'aggregation_interval', parseInt(advanceSettings.aggregation_interval));
	}

}
