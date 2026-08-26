import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { run } from '@ember/runloop';
import { reads } from 'macro-decorators';
import { task } from 'ember-concurrency';
import { INTEGRATIONS_PER_PAGE } from 'freshservice/constants/ams/integration';
import { APP_NAME } from 'freshservice/constants/app-constants';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { SERVICE_VIEW_TRASH } from 'freshservice/constants/services/view-config';
import { MODULE_URLS } from 'freshservice/utils/common';
import { AMS_UTILS } from 'freshservice/utils/ams-utils';
import { MODULES } from 'freshservice/constants/ams/common';

export default class ModuleAmsServicesAlertConfigurationsComponent extends Component {
	perPageRecords = INTEGRATIONS_PER_PAGE;
	appName = APP_NAME;
	adminHomeUrl = MODULE_URLS.admin_home;
	integrationRoutes = EMBER_ROUTES.alert_integration;
	integrationsTaskInstance = this.args.integrationsTaskInstance;

	@service router;
	@service store;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service('alerts') alertsService;
	@service('services') servicesService;
	@service('alert-integration') integrationService;

	@tracked isExistingMToolModalOpen = false;
	@tracked integrations = A([]);
	@tracked error = false;
	@tracked meta = {};
	@tracked sources = A([]);
	@tracked page = 1;

	@reads('meta.total_count') totalCount;

	get isTrashView() {
		return this.selectedView.id === SERVICE_VIEW_TRASH;
	}

	get selectedView() {
		return this.servicesService.getActiveViewModel();
	}

	get isAMSEnabledWs() {
		return this.currentAccount.hasWorkspaceFeature('alert_management');
	}

	get canConfigureAlertManagementWs() {
		return this.currentUser.hasAbility('configure_alert_management', this.workspaceId);
	}

	get workspaceId() {
		return this.currentAccount.isSingleWsMode ? this.currentAccount.currentWorkspaceId : this.args.model.workspaceId;
	}

	get isWsSimilar() {
		return this.currentAccount.isSingleWsMode || (this.currentAccount.currentWorkspaceId === this.args.model.workspaceId);
	}

	get canShowAddMonTool() {
		const canShowAddTool = (this.servicesService.canScopeManageAsset(this.args.model) && !this.args.model.deleted && this.alertsService.canConfigureAms(this.workspaceId));
		return canShowAddTool && this.isAMSEnabledWs && this.isWsSimilar;
	}

	get showAddMonToolNonESM() {
		// TODO: We need to remove `canManageAlerts` condition once ESM migration done to all account
		return !this.args.model.deleted
						&& (this.alertsService.canConfigureAMS || this.alertsService.canManageAlerts)
						&& this.alertsService.isAMSEnabled;
	}

	get isAmsEnabled() {
		return this.alertsService.isAMSEnabled;
	}

	@task(function* () {
		if (!this.integrationsTaskInstance && !this.isTrashView) {
			this.integrationsTaskInstance = this.integrationService.loadIntegrationsAndSourceList;
			this.loadIntegrations({
				page: 1,
				per_page: this.perPageRecords,
				module_name: MODULES.SERVICES,
				entity_id: this.args.model.id
			}, this.args.model);
		}
		if (this.integrationsTaskInstance.isRunning) {
			yield this.args.integrationsTask;
		}
		if (this.args.integrations) {
			this.integrations = this.args.integrations;
			this.error = this.args.error;
			this.meta = this.args.meta;
			this.sources = this.args.sources;
		}
	}) initTask;

	constructor() {
		super(...arguments);
		if(!this.isTrashView && this.isAmsEnabled)	{
			this.initTask.perform();
		}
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
	editIntegration(integrationId) {
		this.router.transitionTo(this.integrationRoutes.show.name, integrationId);
	}

	@action
	setPageNav(page) {
		this.page = page;
		this.loadIntegrations({
			page,
			per_page: this.perPageRecords,
			module_name: MODULES.SERVICES,
			entity_id: this.args.model.id
		}, this.args.model);
		run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 100);
	}

	@action
	onAssociateMtoolClose(isSuccess = false) {
		this.isExistingMToolModalOpen = false;
		isSuccess && this.setPageNav(1);
	}
}
