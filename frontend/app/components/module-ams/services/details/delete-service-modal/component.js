import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { INTEGRATION_TOOL_LOGO_PATHS } from 'freshservice/constants/itom';
import { INTEGRATIONS_PER_PAGE } from 'freshservice/constants/ams/integration';
import { AMS_UTILS } from 'freshservice/utils/ams-utils';
import { SERVICE_VIEW_TRASH } from 'freshservice/constants/services/view-config';
import { MODULES } from 'freshservice/constants/ams/common';

export default class ModuleAmsServicesDeleteServiceModalComponent extends Component {
  perPageRecords = INTEGRATIONS_PER_PAGE;
	integrationToolLogoPaths = INTEGRATION_TOOL_LOGO_PATHS;
	integrationsTaskInstance = this.args.integrationsTaskInstance;

  @service flashMessages;
	@service store;
	@service intl;
	@service ('alert-integration') integrationService;
	@service('services') servicesService;
	@service('alerts') alertsService;

	@tracked integrations = A([]);
	@tracked sources = A([]);
	@tracked error = false;
	@tracked meta = {};
	@tracked currentPage = 1;
	@tracked serviceName = {};

  get paginateIntegrations() {
    return this.meta.next != null;
  }

	get isTrashView() {
		return this.selectedView.id === SERVICE_VIEW_TRASH;
	}

	get selectedView() {
		return this.servicesService.getActiveViewModel();
	}

	get isAmsEnabled() {
		return this.alertsService.isAMSEnabled;
	}

	setTranslationsText() {
		let translatedText = this.intl.t('fs.services.delete_service.desc', {trash: '|'}).split('|');
		this.deleteDescription = {prefix: translatedText[0] , suffix: translatedText[1]};
	}

	truncateServiceName() {
		let serviceName = this.args.model.name;
		const serviceLength = serviceName.length;
		this.serviceName = {prefix: serviceName.substring(0, serviceLength-8), suffix: serviceName.substring(serviceLength-8, serviceLength)};
	}

  @task(function* () {
		if (!this.isTrashView && !this.integrationsTaskInstance) {
			this.integrationsTaskInstance = this.integrationService.loadIntegrationsAndSourceList;
			this.loadIntegrations({
				page: 1,
				per_page: this.perPageRecords,
				module_name: MODULES.SERVICES,
				entity_id: this.args.model.id
			}, this.args.model);
		}
		if (this.integrationsTaskInstance?.isRunning) {
			yield this.args.integrationsTask;
		}
		if (this.args.integrations) {
			this.integrations = this.args.integrations;
			this.error = this.args.error;
			this.meta = this.args.meta;
			this.sources = this.args.sources;
		}
	}) initTask;

	@action
  didInsert() {
		if(this.isAmsEnabled) {
			this.initTask.perform();
		}
		this.setTranslationsText();
		this.truncateServiceName();
  }

	@action
	loadIntegrations(params, serviceModel) {
		this.integrationsTaskInstance.perform(params)
		.then(([integrations, sources]) => {
			AMS_UTILS.onIntegrationsLoadSuccess.call(this, [integrations, sources], serviceModel);
		})
		.catch(AMS_UTILS.onIntegrationsLoadError.bind(this));
	}


  @action
  getDescription(type) {
    return this.intl.t(
			type === 1
      ? 'fs.services.delete_service.mapped.only'
      : 'fs.services.delete_service.mapped.current_and_other')
  }

  @action
  loadMoreIntegrations() {
    this.currentPage += 1;
    this.integrationsTaskInstance.perform({
      page: this.currentPage,
      per_page: this.perPageRecords,
      module_name: MODULES.SERVICES,
			entity_id: this.args.model.id
    })
    .then(([integrations, sources]) => {
      AMS_UTILS.onIntegrationsLoadSuccess.call(this, [integrations, sources], this.args.model, true)
    })
    .catch(AMS_UTILS.onIntegrationsLoadError.bind(this));
  }

}

