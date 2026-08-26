import { tracked } from '@glimmer/tracking';
import Service, { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { set } from '@ember/object';
import { isEmpty } from '@ember/utils';
import { task, all } from 'ember-concurrency';

export default class AlertIntegrationService extends Service {

    @service intl;
    @service store;
		@service fetch;
		@service router;
    @service flashMessages;
		@service currentAccount;

	@tracked alertsSourcesList = [];

	/**
	 * @private
	 * @method getSourceList
	 * @param id
	 * @description EC Task for fetching sources using model
	 * @returns {Model<source>}
	 */
	@task(function* (id = null) {
		if (isEmpty(this.alertsSourcesList)) {
			const sources = yield this.store.findAll('source')
				.catch(() => A([]));
			this.alertsSourcesList = A(sources);
		}
		return id ? this.alertsSourcesList.findBy('id', id.toString()) : this.alertsSourcesList;
	}).drop().cancelOn('deactivate') getSourceList;

	/**
	 * @public
	 * @method getIntegrationList
	 * @description EC Task for fetching intgration list
	 * @returns { Model<integration> }
	 */
	@task(function* (params) {
		const integrations = yield this.store.query('integration', params, { reload: true })
			.catch(() => A([]))
		return A(integrations);
	}).drop().cancelOn('deactivate') getIntegrationList;

	/**
	 * @public
	 * @method loadIntegrationsAndSourceList
	 * @description EC Task for fetching intgration list and source list concurrently.
	 * @returns { Model<integration>, Model<source> }
	 */
	@task(function* (params) {
		return yield all([
			this.getIntegrationList.perform(params),
			this.getSourceList.perform()
		]);
	}).drop().cancelOn('deactivate') loadIntegrationsAndSourceList;

	/**
	 * @public
	 * @method getIntegrationById
	 * @param id
	 * @returns { Model<integration> }
	 */
	@task(function* (integrationId){
		return yield this.store.findRecord('integration', integrationId, { reload: true })
			.catch(() => {});
	}).drop().cancelOn('deactivate') getIntegrationById;

	/**
	 * @public
	 * @method getIntegrationAndSourceById
	 * @param id
	 * @description EC Task for fetching intgration model and the related source model concurrently.
	 * @returns { Model<integration>, Model<source> }
	*/
	@task (function* (integrationId) {
		const [integration, sources] = yield all([
			this.getIntegrationById.perform(integrationId),
			this.getSourceList.perform()
		]);
		const source = sources.findBy('id', integration.sourceId.toString());

		return [integration, source];
	}).drop().cancelOn('deactivate') getIntegrationAndSourceById;

	@(task(function* (ids, moduleName) {
		if(!ids.length) {
			return [];
		}
		return yield this.store.query('integration', {
			ids: ids.toString(),
			module_name: moduleName
		}, {reload: true});
	}).enqueue()) getIntegrationWithIds;

	/**
	 * @description Validate the integration form with the given validation parameters.
	 * @method doValidations
	 * @param {Model<integration>} integration
	 * @param {boolean} isPartial
	 * @returns {boolean}
	 */
	async doValidations(integration, isPartial) {

		let { validations } = await integration.validate(), payloadValidations, severityValidations;
		set(integration, "hasErrors", !validations.isValid);

		if (isPartial || this.currentAccount.hasTempFeature('itom_alert_custom_fields')) {
			return validations.isValid;
		}

		payloadValidations = await integration.payloadMappings.validate();
		severityValidations = await integration.severityMappings.validate();

		set(integration.payloadMappings, "hasErrors", !payloadValidations.validations?.isValid);
		set(integration.severityMappings, "hasErrors", !severityValidations.validations?.isValid);

		if(validations.errors?.length) {
			this.scrollAnimate(validations);
		}
		else if(payloadValidations.validations.errors?.length) {
			this.flashMessages.danger(this.intl.t('fs.ams.admin.alert_integration.payload_mapping.validation_toast_text'));
			this.scrollAnimate(payloadValidations.validations);
		}
		else if (severityValidations.validations.errors?.length) {
			this.scrollAnimate(severityValidations.validations);
		}
		else {
			return (validations.isValid && payloadValidations.validations?.isValid && severityValidations.validations?.isValid);
		}
	}

	/**
	 * scroll to the first positioned error element in the page.
	 * @param {object} validator
	 */
	scrollAnimate(validator) {
		run.later(() => window.scrollTo({ top: document.querySelector(`[data-field-key="${validator.errors[0].attribute}"]`).offsetTop, behavior: 'smooth' }), 100);
	}

	/**
	 * Common transition handler for alert integration if not saved
	 * @public
	 * @method handleTransition
	 * @param transition: Object
	 */
	handleTransition(transition) {
		if (transition.isAborted) {
			return;
		}
		if (this.integration.hasDirtyAttributes && !this.integration.isDeleted && transition.to.name != this.router.currentRoute.name) {
			const hasUserCancelled = !confirm(this.intl.t('fs.ams.admin.integration.unsaved_changes_warning'));
			if(hasUserCancelled) {
				transition.abort();
			}
			else{
				this.integration.rollbackAttributes();
			}
		}
	}
}
