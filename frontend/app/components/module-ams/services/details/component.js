import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { underscore } from '@ember/string';
import { task } from 'ember-concurrency';
import { TABS } from 'freshservice/constants/services/common';
import { INTEGRATIONS_PER_PAGE } from 'freshservice/constants/ams/integration';
import { AMS_UTILS } from 'freshservice/utils/ams-utils';
import { SERVICE_VIEW_DEFAULT } from 'freshservice/constants/services/view-config';
import { SERVICE_VIEW_TRASH } from 'freshservice/constants/services/view-config';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { isStatusPageComponentAssociated } from 'freshservice/utils/modules/ams/status-page-service-components';
import { MODULES } from 'freshservice/constants/ams/common';
import { hookDynamicBannerBasedCalc	} from 'freshservice/utils/common';

export default class AmsServicesDetailsComponent extends Component {
	perPageRecords = INTEGRATIONS_PER_PAGE;
	integrationsTask = null;
	displayStateBlocked = false;

	@service flashMessages;
	@service intl;
	@service router;
	@service store;
	@service services;
	@service currentAccount;
	@service('services') servicesService;
	@service('alerts') alertsService;
	@service('oncall-schedule') oncallScheduleService;
	@service('alert-integration') integrationService;
	@service fetch;

	@tracked customFields = A([]);
	@tracked assetType = null;
	@tracked serviceTypeModel = null;
	@tracked serviceModel = null;
	@tracked showEditModel = false;
	@tracked isDeleteModalVisible = false;
	@tracked isDltConfirmationVisible = false;
	@tracked integrations = A([]);
	@tracked error = false;
	@tracked meta = {};
	@tracked sources = A([]);
	@tracked deleteForeverModalActive = false;
	@tracked hasServiceComponentsForSelectedWS = false;

	tabs = TABS;

	get breadcrumbs() {
        let items = [];
        items.push({
			title: this.intl.t("fs.services.title") + (!this.isDefaultAllView ? '-' + this.intl.t("fs.services.view.short_name." + this.selectedView.id) : ''),
			testId: "go-to-services-list-page",
			linkToPjax: {
				transitionTo: {
					name: "services.view.index"
				}
			}
		});
        if(this.serviceModel?.name) {
            items.push({
                title: this.serviceModel.name,
                testId: 'service-details-title'
            });
        }
		return items;
	}

	get isTrashView() {
		return this.selectedView.id === SERVICE_VIEW_TRASH;
	}

	get healthKey() {
		const typeFields = this.serviceModel?.typeFields || {};
		const healthStatus = typeFields[`health_${this.serviceTypeModel.id}`];
		return underscore(healthStatus || '');
	}

	get isDefaultAllView() {
		return this.selectedView.id === SERVICE_VIEW_DEFAULT;
	}
	get selectedView() {
		return this.servicesService.getActiveViewModel();
	}

	get canEditService() {
		return this.servicesService.canScopeManageAsset(this.serviceModel);
	}

	get canDeleteService() {
		return this.servicesService.canScopeDeleteAsset(this.serviceModel);
	}

	get isAmsEnabled() {
		return this.alertsService.isAMSEnabled && !this.isTrashView;
	}

	setTranslationsText() {
		let translatedText = this.intl.t('fs.services.delete_service.desc_without_integration', {trash: '|'}).split('|');
		this.deleteDescription = {prefix: translatedText[0] , suffix: translatedText[1]};
	}

	@task(function* () {
		this.serviceModel = yield this.services.getServiceDetails.perform(this.args.model.id);
		this.serviceTypeModel = yield this.services.getServiceAsset.perform();
		this.assetType = this.store.peekRecord('asset-type', this.serviceModel.assetTypeId);
	}) loadServiceModel;

	@task(function* () {
		yield this.loadServiceModel.perform();
		if(this.isAmsEnabled && !this.isTrashView)	{
			yield this.integrationsTask = this.integrationService.loadIntegrationsAndSourceList.perform({
				page: 1,
				per_page: this.perPageRecords,
				module_name: MODULES.SERVICES,
				entity_id: this.args.model.id
			})
			.then(([integrations, sources]) => {
				this.serviceModel.hasIntegrations = !integrations.meta?.total_count;
				AMS_UTILS.onIntegrationsLoadSuccess.call(this, [integrations, sources], this.serviceModel);
			})
			.catch(AMS_UTILS.onIntegrationsLoadError.bind(this));
		}
		else {
			this.displayStateBlocked = true;
		}
		run.later(() => this.scrollToTop(), 100);
	}) initTask;

	@task(function* () {
		yield this.initTask.perform();
		if(this.integrations.length) {
			this.isDeleteModalVisible = true;
		}
		else {
			this.isDltConfirmationVisible = true;
		}
	}) deleteTask;

	@action
	toggleEditModel(flag) {
		this.showEditModel = flag;
	}

	@action
	onUpdateSuccess() {
		this.toggleEditModel(false);
		this.loadServiceModel.perform();
	}

	@action
	didInsert() {
		this.setTranslationsText();
		this.initTask.perform();
	}

	@action
  async onDeleteService() {
		const onDeleteSuccess = () => {
			this.router.transitionTo(EMBER_ROUTES.services.view.index.name);
			run.later(() => {
				this.flashMessages.success(this.intl.t("fs.services.status_texts.delete_success"));
			}, 100)
		}

		const onDeleteFailure = () => {
			this.flashMessages.danger(this.intl.t('fs.services.status_texts.delete_failure'));
		}

		await this.servicesService.deleteRecord(this.serviceModel, onDeleteSuccess.bind(this), onDeleteFailure.bind(this))
  }

	@action
	confirmDeleteService() {
		let workspaceId = this.serviceModel.workspaceId;
		isStatusPageComponentAssociated(workspaceId, this.serviceModel.id, this.fetch, this.currentAccount.hasFeature('status_page'))
		.then((isAssociated) => this.hasServiceComponentsForSelectedWS = isAssociated);
		this.deleteTask.perform();
	}

	@action
	confirmDltServiceNoIntegration() {
		this.onDeleteService();
  }

  @action
	confirmDeleteForever() {
		this.deleteForeverModalActive = true;
	}

	@action
	onDeleteForever() {
		this.services.deleteForever(this.serviceModel, () => {
			this.deleteForeverModalActive = false;
			this.router.transitionTo(EMBER_ROUTES.services.view.index.name);
		});
	}

	@action
	onRestore() {
		this.services.restore(this.serviceModel, () => {
			this.router.transitionTo(EMBER_ROUTES.services.view.index.name);
		});
	}

	@action
	scrollToTop() {
		// scroll to top when render is complete
		setTimeout(() => {
			window.scrollTo(0, 0);
		}, 0);
	}

}
