import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from "@ember/object";
import { task } from 'ember-concurrency';
import { setProperties } from '@ember/object';
import { inject as service } from '@ember/service';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { GALLERY_FRAME_ID } from 'freshservice/constants/admin/marketplace';
import { TASK_USAGE_URL, FREE_TASKS_LIMIT, TRIAL_PLAN_ID } from 'freshservice/constants/admin/connector-apps';
import { MKP_DEVOPS_MAPPING } from 'freshservice/constants/devops';

export default class AdminConnectorAppsAppsComponent extends Component {
	@service currentAccount;
	@service currentUser;
	@service marketplaceAdapter;
	@service fetch;
	@service flashMessages;
	@service intl;
	@service router;
	@service devops;

	@tracked showGalleryApp = false;
	@tracked selectedMarketPlaceApp;
	@tracked showApps = false;
	@tracked appCollections = {
		installedApps: [],
		availableApps: []
	}
	@tracked showFreeTaskExhausted;
	@tracked showPaidTaskExhausted;
	@tracked showMaxPercentageUsed;
	@tracked tasksLoaded = false;
	@tracked taskUsage;
	@tracked showFreeTask;
	@tracked taskUsageDetails;

	usagePercentage;
	freeTasksLimit = FREE_TASKS_LIMIT;

	get hasAppInstalled() {
		return this.appCollections.installedApps.length > 0;
	}

	get isDevopsPlatformEnabled() {
		return this.currentAccount.hasFeature('devops_platform');
	}

	get canEditInstalledApps() {
		return this.currentUser.hasAbility('manage_account');
	}

	constructor() {
		super(...arguments);
		this.loadMktApps.perform();
	}

	@(task(function*() {
		const mpMethods = yield this.marketplaceAdapter.initializeMarketplaceManager({ page: 'connectorApps', frameId: GALLERY_FRAME_ID });
		const connectorApps = yield this.marketplaceAdapter.marketplaceManager.getCollections({ name: 'connector_apps', include: 'installed' });
		if(this.isDevopsPlatformEnabled) {
			yield mpMethods.getApps({location: 'full_page_app'});
		}
		connectorApps.apps?.forEach(app => app.installed ? this.appCollections.installedApps.push(app) : this.appCollections.availableApps.push(app));
		this.showApps = true;
		this.checkTaskUsage();
	})) loadMktApps;

	checkTaskUsage() {
		if(this.hasAppInstalled) {
			this.loadTaskUsage.perform();
		} else {
			this.showFreeTask = true;
			this.tasksLoaded = true;
		}
	}

	@(task(function*() {
		this.tasksLoaded = false;
		this.taskUsage = yield this.fetch.request(TASK_USAGE_URL, {})
		.catch(() => {
			this.showFreeTask = true;
		});
		if(!this.taskUsage || !this.taskUsage.task_limit) {
			this.showFreeTask = true;
		} else {
			this.setTaskPlanDetails();
			this.showFreeTask = false;
		}
		this.tasksLoaded = true;
	}).drop()) loadTaskUsage;

	setTaskPlanDetails() {
		const isTrialPlan = this.taskUsage.plan_id === TRIAL_PLAN_ID;
		this.taskUsageDetails = { taskUsage: this.taskUsage, isTrialTask: isTrialPlan };
		if(this.taskUsage.task_count >= this.taskUsage.task_limit) {
			if(isTrialPlan) {
				this.taskUsageDetails.showFreeTaskExhausted = true;
			} else {
				this.taskUsageDetails.showPaidTaskExhausted = true;
			}
		} else {
			this.taskUsageDetails.usagePercentage = Math.round((100 * this.taskUsage.task_count) / this.taskUsage.task_limit);
			if(this.taskUsageDetails.usagePercentage >= 90) {
				this.taskUsageDetails.showMaxPercentageUsed = true;
			}
		}
	}

	@action
	loadApp(app) {
		this.selectedMarketPlaceApp = app;
		this.showGalleryApp = true;
	}

	@action
	beforeGalleryLoad() {
		this.args?.onAppSelect(this.selectedMarketPlaceApp, this.onAppInstall.bind(this));
	}

	onAppInstall() {
		this.showGalleryApp = false;
		const appIndex = this.appCollections.availableApps.findIndex(app => app.id === this.selectedMarketPlaceApp.id);
		this.appCollections.availableApps.splice(appIndex, 1);
		setProperties(this.selectedMarketPlaceApp, {
			installed: true,
			enabled: true
		});
		const isNoAppInstalledAlready = this.appCollections.installedApps.length === 0;
		this.appCollections.installedApps.push(this.selectedMarketPlaceApp);
		this.appCollections = deepCloneNestedObject(this.appCollections);
		isNoAppInstalledAlready && this.checkTaskUsage();
	}

	@action
	onConfigure(app, e) {
		e.stopPropagation();
		if(this.isDevopsPlatformEnabled && MKP_DEVOPS_MAPPING[app.name]) {
			const selectedDevopsApp = this.devops.devopsApps?.find(devopsApp => devopsApp.id === app.id);
			if(selectedDevopsApp?.configs?.installed_app_id) {
				this.router.transitionTo('admin.devops_tools.show', selectedDevopsApp.configs.installed_app_id);
				return;
			}
		}

		this.router.transitionTo('admin.connector-apps.show', app.id, { queryParams: { name: app.locale.texts.display_name } });
	}

}
