import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';
import { CONNECTIONS_INFO, RECIPES_INFO, DEVOPS_TOOLS } from 'freshservice/constants/devops';
import { GALLERY_FRAME_ID } from "freshservice/constants/admin/marketplace";

const tabNames = ['overview','connections', 'recipes'];
export default class AdminDevopsDetailComponent extends Component {
    @tracked activeTabIndex;
    @tracked appDetails;
    @tracked selectedItem = window.location.hash.substring(1);
    @tracked galleryAppView = false;
    @tracked disableTab = false;

    @service fetch;
    @service router;
    @service intl;
    @service flashMessages;
    @service marketplaceAdapter;
    @service devops;
    @service currentAccount;

    installedApplicationId = this.router.currentRoute.attributes.id;
    selectedApp ={};
    devopsApps;

    constructor() {
        super(...arguments);
        if(!tabNames.includes(this.selectedItem)) {
            this.selectedItem = DEVOPS_TOOLS.OVERVIEW;
        }
        this.activeTabIndex = tabNames.indexOf(this.selectedItem);
        this.loadDevopsAppsAndEditConfigs.perform();
    }

    get showLoader() {
        return this.loadDevopsAppsAndEditConfigs.isRunning;
    }

    get emptyStateInfo() {
        return this.selectedItem === pluralize(DEVOPS_TOOLS.CONNECTION) ? CONNECTIONS_INFO : RECIPES_INFO
    }

    get breadcrumbs() {
        let bc = [];
        bc.push({
            title: this.intl.t("fs.devops.admin_header_title"),
            testId: 'admin-devops-title',
            linkToPjax: {
              transitionTo: {
                name: "admin.devops_tools"
              },
            },
          })
        if(this.appDetails && this.appDetails.label) {
            bc.push({
				title: this.appDetails.label,
				testId: 'app-details-label'
			})
        }
		return bc;
	}

    @(task(function*() {
        //initializing marketplace, inorder to set the apps with configs in devops service
        let mpMethods = yield this.marketplaceAdapter.initializeMarketplaceManager({ page: 'integrationHub', frameId: GALLERY_FRAME_ID });

        //intializing the devops collections to fetch installed devops apps
        this.devopsApps =  yield this.marketplaceAdapter.marketplaceManager.getCollections({ name: 'DevOps', include: 'installed' });

        //since intializemarketplace method is not returning promise, we need this to fetch apps with configs from marketplace
        yield mpMethods.getApps({location: 'full_page_app'});

        //if marketplace introduces method to fetch configs, we can directly consume it here
        let allApps = [...this.devops.devopsApps];

        //filtering the particular app based on the url which has installed app id in the configs
        let selectedAppWithConfig = allApps?.find(app => app.configs.installed_app_id == this.installedApplicationId);

        //filtering the particular devops apps from the list of apps with configs which is used for edit app settings
        this.selectedApp = [...this.devopsApps.apps].find(app => app.id == selectedAppWithConfig.app_id);

        //assigning the displayName from app with configs to the selected devops apps 
        this.selectedApp.displayName = selectedAppWithConfig.display_name || this.selectedApp.locale.texts.display_name;

        //assigning those updated devops apps to the devops service to fetch those apps in the dropdown in credentials
        this.devops.selectedDevopsApp = this.selectedApp;
    }).drop()) loadEditAppConfigs;

    @(task(function*() {
        yield this.loadEditAppConfigs.perform();
        yield this.loadDevopsApps.perform();
    }).drop()) loadDevopsAppsAndEditConfigs;

    @action
    editApp() {
        this.galleryAppView = true;
    }

    @action
    onTabChange(tab) {
        this.selectedItem = tab;
    }

    @action
    disableTabFn(value) {
        this.disableTab = value;
    }

    @action
    beforeGalleryLoad() {
        this.args.toggleMkpApp && this.args.toggleMkpApp(this.selectedApp, this.onAppInstall);
    }

    @(task(function*() {
        yield this.fetch.request(`devops-platform/applications/installed?installed_application_id=${this.installedApplicationId}`).then(appDetails => {
            this.appDetails = appDetails[0];
            this.appDetails.name = this.selectedApp.name;
        }).catch((err) => {
            let errorCode = err.errors?.[0].code;
            this.flashMessages.danger(this.intl.t(errorCode ?  `fs.devops.exceptions.${errorCode}`: 'fs.errors.something_went_wrong'));
        });
    }).drop()) loadDevopsApps;
}
