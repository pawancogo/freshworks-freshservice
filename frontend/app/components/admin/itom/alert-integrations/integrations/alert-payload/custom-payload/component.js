import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { inject as service } from '@ember/service';
import { isArray } from '@ember/array';
import { task } from 'ember-concurrency';
import { and, alias } from 'macro-decorators';
import { isJsonValid, jsonStringify, safeJsonParse } from 'freshservice/utils/common';
import { SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/ams/common';
import { SERVICE_MAPPING_TYPE } from 'freshservice/constants/services/common';

export default class AdminItomAlertIntegrationsCustomAlertPayloadComponent extends Component {

	@service intl;
	@service store;
	@service router;
	@service flashMessages;
	@service('alert-integration') integrationService;

	supportArticleLink = SUPPORT_ARTICLE_LINKS.INTEGRATION;

	@tracked customPayload = null;
	@tracked isTouched = false;

	@alias('args.model') integration;
	@and('isTouched', 'isCustomPayloadInvalid') showFormatError;

	get parsedCustomPayload() {
		return safeJsonParse(this.customPayload);
	}

	get isCustomPayloadInvalid() {
		return !isJsonValid(this.customPayload) || isArray(this.parsedCustomPayload) || Object.keys(this.parsedCustomPayload).length === 0;
	}

	get isPayloadEqual() {
		return this.comparePayload(this.integration.payload, this.parsedCustomPayload);
	}

	get customPayloadErrorMessage() {
		if (this.isCustomPayloadInvalid) {
			return isArray(this.parsedCustomPayload)
					? this.intl.t('fs.ams.admin.integration.validation.array_not_allowed')
					: this.intl.t('fs.validation.invalid_json');
		}
		return '';
	}

	get isNewIntegrationNameUpdated() {
		return this.args.isNewIntegration && this.integration.name;
	}

	@task(function* () {
		const queryParams = this.router.currentRoute.queryParams;

		this.isTouched = true;

		if(this.isCustomPayloadInvalid) return;

		if(!this.integration.hasDirtyAttributes && this.isPayloadEqual) return;

		const isValid = yield this.integrationService.doValidations(this.integration, true);
		if(!isValid) return;

		this.integration.payload = this.parsedCustomPayload;
		// Reset fragments - payloadMappings, if payload is modified.
		this.integration.payloadMappings = this.store.createFragment('fragments/alert-integration/payload-mappings');

		if(this.args.isNewIntegration && queryParams?.ref_id) {
			this.integration.assetMappingSettings = {
				type: SERVICE_MAPPING_TYPE.DEFAULT_MAPPING,
				asset_id: queryParams?.service_id,
				asset_ref_id: queryParams?.ref_id,
				module_name: 'services'
			};
		}

		let onSuccess = () => {
			this.flashMessages.clearMessages();
			const successMsg = this.args.isNewIntegration ? 'fs.ams.admin.integration.status_texts.creation_success' : 'fs.ams.admin.alert_integration.custom_alert_payload.saved';
			this.flashMessages.success(this.intl.t(successMsg));
			this.integrationService.createdIntegration = this.integration.id;
			run.later(() => this.args.onSuccess(this.integration.id, {service_id: queryParams?.service_id}), 100);
		}

		yield this.integration.save({
			adapterOptions: {
				deactivateIntegration: true
			}
		})
			.then(onSuccess.bind(this))
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})

	}).drop() saveAlertPayloadTask;

	constructor(){
    super(...arguments);
		this.customPayload = this.integration.payload ? jsonStringify(this.integration.payload, null, 2) : "";
	}

	comparePayload(obj1, obj2) {
		return jsonStringify(obj1) === jsonStringify(obj2);
	}

	@action
	saveCustomPayload(){
		this.saveAlertPayloadTask.perform();
	}

  @action
	handlePayloadInputEvent(event) {
		this.customPayload = event.target.value;
	}

  @action
  handlePayloadFocusOutEvent(){
    this.isTouched = true;
  }

	willDestroy() {
		super.willDestroy(...arguments);
		this.integration.rollbackAttributes();
	}

}
