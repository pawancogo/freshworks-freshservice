import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { action, set } from '@ember/object';
import { task } from 'ember-concurrency';
import { INTEGRATION_TOOL_LOGO_PATHS } from 'freshservice/constants/itom';
import { INTEGRATIONS_PER_PAGE } from 'freshservice/constants/ams/integration';
import { AMS_UTILS } from 'freshservice/utils/ams-utils';
import { SERVICE_MAPPING_TYPE } from 'freshservice/constants/services/common';
import { handleException } from 'freshservice/utils/roles-utils';

export default class ModuleAmsMapExistingMTool extends Component {
  
	perPageRecords = INTEGRATIONS_PER_PAGE;
	integrationToolLogoPaths = INTEGRATION_TOOL_LOGO_PATHS;
	serviceNames = {};

	@service flashMessages;
	@service intl;
	@service store;
	@service('services') servicesService;
	@service ('alert-integration') integrationService;
	
	@tracked isExistingMToolModalOpen = true;
	@tracked isConfirmMapServiceActive = false;
	@tracked selectedIntegration = null;
	@tracked integrations = A([]);
	@tracked sources = A([]);
	@tracked error = false;
	@tracked meta = {};
	@tracked currentPage = 1;

	get hasNextPage() {
		return this.meta?.next != null;
	}

	get isMtoolBannerClosed() {
		const isBannerClosed = !!this.servicesService.mtoolExistingMapInfoBannerState?.isClosed;
		return isBannerClosed === false ? isBannerClosed : true;
	}

	
	@(task(function* (isNext=false) {
		isNext && (this.currentPage = this.currentPage + 1);
		const respIntegration = yield this.integrationService.loadIntegrationsAndSourceList.perform({ 
			page: this.currentPage,
			per_page: this.perPageRecords,
			module_name: 'services'
		})
		.then(([integrations, sources]) => {
			integrations = integrations.filter((mtool) => (
				mtool.assetMappingSettings.type !== 2 
				&& mtool.assetMappingSettings.asset_id !== +this.args.model.id
			));
			AMS_UTILS.onIntegrationsLoadSuccess.call(this, [integrations, sources], null, true);
			return integrations;
		})
		.catch(AMS_UTILS.onIntegrationsLoadError.bind(this));
		yield this.loadServices.perform(respIntegration);
		if(this.hasNextPage && this.integration.length < 30){
			yield this.loadIntegrations.perform(true);
		}
	}).restartable()) loadIntegrations;

	@(task(function* (integrations) {
		const serviceIds = {};
		let mappedService;
		integrations.forEach(integration => {
			const assetId = integration.assetMappingSettings?.asset_id;
			if(assetId !== undefined) {
				serviceIds[assetId] = true;
			}
		});
		const mappedServices = yield this.servicesService.getServiceWithIds.perform(Object.keys(serviceIds));
		integrations.forEach(integration => {
			mappedService = mappedServices.find(service => service.id == integration.assetMappingSettings?.asset_id);
			if(mappedService) {
				set(integration, 'service', mappedService);
			}
		});
	}).restartable()) loadServices;

	@action
	didInsert() {
		this.loadIntegrations.perform();
	}

	@action
	getEditIntegrationURI(integration) {
		return `/ws/${integration.workspaceId}/a/admin/itom/alert-integrations/${integration.id}`;
	}

	@action
	getServiceName(serviceId) {
		return (serviceId && this.store.peekRecord('services', serviceId)) || '';
	}

	@action
	onSelectIntegration(integration) {
		this.selectedIntegration = integration;
	}

	@action
	onAssociateMtool() {
		if(!this.selectedIntegration) {
			this.args.onCloseModal();
			return;
		}
		if(this.selectedIntegration?.assetMappingSettings.asset_id) {
			this.isExistingMToolModalOpen = false;
			this.isConfirmMapServiceActive = true;
		} else {
			this.onAssociateConfirm();
		}
	}

	@action
	onAssociateConfirm() {
		this.selectedIntegration.assetMappingSettings = {
			type: SERVICE_MAPPING_TYPE.DEFAULT_MAPPING,
			asset_id: this.args.model.id,
			asset_ref_id: this.args.model.assetRefId,
			module_name: 'services'
		}
		this.selectedIntegration.save().then(() => {
			this.isExistingMToolModalOpen = false;
			this.isConfirmMapServiceActive = false;
			this.flashMessages.success(this.intl.t('fs.services.alert_configurations.map_mtool.ass_success'));
			this.args.onCloseModal(true);
		}).catch(e => {
			handleException({
				errors: e.errors,
				fallbackLocaleKey: 'fs.errors.something_went_wrong',
				flashMessages: this.flashMessages,
				intl: this.intl
			});
			this.args.onCloseModal();
		});
	}

	@action
	onCloseBanner() {
		this.servicesService.mtoolExistingMapInfoBannerState = {isClosed: true};
	}
}