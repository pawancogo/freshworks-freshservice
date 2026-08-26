import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { action, set } from '@ember/object';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { PAYLOAD_MAPPING_NOTIFICATION } from 'freshservice/constants/ams/integration';

export default class AdminItomAlertIntegrationsAdvancedSettingsSliderModalComponent extends Component {
	@reads('args.model') model;

	@tracked isDirty = false;
	@tracked advancedSettings = {};
	@tracked isReopenIntervalValid = true;
	@tracked isAggregationIntervalValid = true;
	@tracked originalAdvancedSettings = {};
	@tracked changedAttrs = {};
	@service flashMessages;
	@service intl;
	@service currentAccount;

	constructor() {
		super(...arguments);
		this.originalAdvancedSettings = { ...this.args.model.advanced_settings };
		this.advancedSettings = { ...this.args.model.advanced_settings };
	}

	get isSubmitEnabled() {
		return this.isDirty && this.isReopenIntervalValid && this.isAggregationIntervalValid;
	}

	get isAlertLogPayloadEnabled() {
		return this.currentAccount.hasTempFeature('itom_alert_log_payload') && !this.args.model.email;
	}

	snapshotPayloadEdits() {
		const changedModelAttrs = Object.keys(this.args.model.changedAttributes());
		const isPayloadChanged = changedModelAttrs.some((attr) => ['payload', 'payloadLabels'].includes(attr));
		if (isPayloadChanged) {
			changedModelAttrs.forEach((attr) => {
				if (['payload', 'payloadLabels'].includes(attr)) {
					this.changedAttrs[attr] = this.args.model.changedAttributes()[attr][1];
				}
			});
		}
	}

	restorePayloadEdits() {
		Object.keys(this.changedAttrs).forEach((attr) => {
			set(this.args.model, attr, this.changedAttrs[attr]);
		});
	}

	/**
	 * This task checks if the isDirty flag is false. If it is not dirty, it returns and does nothing.
	 * It updates a property in the advancedSettings object.
	 * Then, it deletes the multiplier property from advancedSettings and assigns the remaining properties to the advanced_settings property of the integration object.
	 * After that, it defines an onSuccess callback function which clears any flash messages, displays a new success message.
	 * And it performs some navigation based on the current route.
	 * If the isReopenIntervalValid and isAggregationIntervalValid flag is true, it saves the integration object, executes the onSuccess callback upon success, and displays an error message if there is an error.
	 */
	@task(function* () {
		if (!this.isDirty || !this.isReopenIntervalValid || !this.isAggregationIntervalValid) {
			return;
		}
		this.isSaveFailed = false;
		set(this.advancedSettings, 'reopen_interval', this.advancedSettings.reopen_interval * this.advancedSettings.multiplier);
		delete this.advancedSettings.multiplier;
		set(this.args.model, 'advanced_settings', this.advancedSettings)

		const onSuccess = () => {
			this.flashMessages.clearMessages();
			this.flashMessages.success(this.intl.t('fs.ams.admin.alert_integration.advanced_settings.saved'));
			this.originalAdvancedSettings = { ...this.args.model.advanced_settings };
			if (this.args.port) {
				this.args.port.postMessage({
					action: 'itom',
					payload: { type: PAYLOAD_MAPPING_NOTIFICATION.UPDATE_ADVANCED_SETTINGS, value: this.args.model.advanced_settings },
				});
			}
			this.restorePayloadEdits();
			this.args.toggleAdvancedSettingsModal();
		};

		const onFailure = () => {
			this.restorePayloadEdits();
			set(this.args.model, 'advanced_settings', this.originalAdvancedSettings); // reset advanced settings on failure
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		};

		this.snapshotPayloadEdits();

		yield this.args.model.save({
			adapterOptions: {
				isAdvancedSettingsSave: true
			}
		})
			.then(onSuccess.bind(this))
			.catch(onFailure.bind(this));
	}).drop() saveAdvancedSettings;

	@action
	onResetAcknowledgeChange() {
		this.isDirty = true;
		set(this.advancedSettings, 'reset_acknowledge_by', !this.resetAcknowledgeValue)
	}

	@action
	updateReopenInterval(reopenInterval) {
		if (reopenInterval.validations.isValid) {
			this.isDirty = true;
			set(this.advancedSettings, 'reopen_interval', parseInt(reopenInterval.reopen_interval))
			set(this.advancedSettings, 'multiplier', parseInt(reopenInterval.multiplier))
		}
		set(this, 'isReopenIntervalValid', reopenInterval.validations.isValid);
	}

	@action
	updateAggregationInterval(advanceSettingsArgs) {
		if (advanceSettingsArgs.validations.isValid) {
			this.onResetAggregationInterval(advanceSettingsArgs);
		}
		set(this, 'isAggregationIntervalValid', advanceSettingsArgs.validations.isValid);
	}

	@action
	onResetAggregationInterval(advanceSettings) {
		this.isDirty = true;
		set(this.advancedSettings, 'aggregation_interval', parseInt(advanceSettings.aggregation_interval));
	}

	@action
	onUpdateDisplayPayload(value) {
		this.isDirty = true;
		set(this.advancedSettings, 'store_raw_payload', value);
	}
}
