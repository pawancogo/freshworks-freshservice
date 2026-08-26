import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { task } from 'ember-concurrency';

import { DEVOPS_APPS_LIST_INFO, MKP_DEVOPS_MAPPING } from 'freshservice/constants/devops';
import { GALLERY_FRAME_ID } from "freshservice/constants/admin/marketplace";

export default class AdminDevopsToolsListComponent extends Component {
    @service marketplaceAdapter;
    @service currentAccount;
    @service router;
    @service fetch;
    @service flashMessages;
    @service devops;
    @service intl;
    @tracked devopsApps = [];
    @tracked galleryAppView = false;
    @tracked modalTriggerId;

    selectedMarketPlaceApp;
    allApps;
    integrateDevopsLinks = DEVOPS_APPS_LIST_INFO;
    descLimit = 100;
    subContentArray = ['fs.devops.sub_content_1', 'fs.devops.sub_content_2', 'fs.devops.sub_content_3', 'fs.devops.sub_content_4'];

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.devops.admin_header_title"),
				testId: 'admin-devops-title'
			}
		];
	}

    constructor() {
        super(...arguments);
        this.loadDevopsApps.perform();
    }

    get isAppInstalled() {
        return  this.devopsApps.some((app) => app.installed) && !this.loadDevopsApps.isRunning;
    }

    @(task(function*() {
        let mpMethods = yield this.marketplaceAdapter.initializeMarketplaceManager({ page: 'integrationHub', frameId: GALLERY_FRAME_ID });
        let data = yield this.marketplaceAdapter.marketplaceManager.getCollections({ name: 'DevOps', include: 'installed' }) || {};

        //since intializemarketplace method is not returning promise, we need this to fetch apps with configs from marketplace
        yield mpMethods.getApps({location: 'full_page_app'});

        data?.apps?.forEach(app => {
            app.logoImg = (
                app.cover_arts?.[0]?.resolutions?.thumb2x?.url ||
                app.cover_arts?.[0]?.resolutions?.thumb?.url
            );
            return app;
        })
        this.devopsApps = [...data.apps]
    })) loadDevopsApps;

    @action
    handleAppClick(selectedApp) {
        this.selectedMarketPlaceApp = selectedApp;
        if(selectedApp.update_url){
            this.args.toggleMkpApp && this.args.toggleMkpApp(this.selectedMarketPlaceApp, this.onAppInstall);
        } else {
            this.modalTriggerId = `#app-id-${selectedApp.id}`;
            this.galleryAppView = true;
        }
    }

    @action
    getUrl(installedApp) {
        let appInfoWithConfig = [...this.devops.devopsApps].find((app) => app.id == installedApp.id);
        if(appInfoWithConfig?.configs?.installed_app_id) {
            return `devops_tools/${appInfoWithConfig?.configs?.installed_app_id}`
        }
    }

    @action
    beforeGalleryLoad() {
        this.args.toggleMkpApp && this.args.toggleMkpApp(this.selectedMarketPlaceApp, this.onAppInstall);
    }

    @action
    async onAppInstall() {
        let appName = this.selectedMarketPlaceApp.name;
        await this.fetch.request(`devops-platform/applications/installed`).then((installedAppDetails) => {
            let installedApp = installedAppDetails.find(app => app.application_id == MKP_DEVOPS_MAPPING[appName].devops_app_id);
            this.router.transitionTo('admin.devops_tools.show', {id: installedApp.id})
        }).catch((err) => {
            let errorCode = err.errors?.[0].code;
            this.flashMessages.danger(this.intl.t(errorCode ?  `fs.devops.exceptions.${errorCode}`: 'fs.errors.something_went_wrong'));
        });
    }
}