import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

export default class AdminConnectorAppsShowComponent extends Component {
	@service currentAccount;
	@service marketplaceAdapter;
	@service router;
    @service intl;

	@tracked selectedApp;
	@tracked isFullpageAppDataLoaded = false;
	@tracked showLoader;

	get routeAppName() {
		return this.router.currentRoute.queryParams?.name;
	}

	get appName() {
		return this.routeAppName || this.selectedApp?.displayName;
	}

	get appDataLoaded() {
		return this.routeAppName || this.isFullpageAppDataLoaded;
	}

	get breadcrumbs() {
		return  [
			{
			  title: this.intl.t("fs.connector_apps.title"),
			  testId: 'connector-apps-title',
			  linkToPjax: {
				transitionTo: {
				  name: "admin.connector-apps.index",
				},
			  },
			},
			{
				title: this.appName,
				testId: 'app-name'
			}
		];
	}

	constructor() {
		super(...arguments);
		this.getFullPageApps.perform();
	}

	@(task(function*() {
		this.showLoader = true;
		const marketplaceManager = yield this.marketplaceAdapter.initializeMarketplaceManager({ page: 'full_page_app'});
		marketplaceManager.getApps({ location: 'full_page_app' }).then((mkpAppDetails)=>{
			this.selectedApp = mkpAppDetails.find(app => app.id == this.router.currentRoute.params.id);
			const appIframeElement = this.selectedApp?.element;
			if(appIframeElement) {
				document.getElementById('full-page-app-container').append(appIframeElement);
				appIframeElement.onload = () => {
					this.selectedApp.trigger({ type: 'app.activated' });
					this.showLoader = false;
				};
			}
			this.isFullpageAppDataLoaded = true;
		});
	})) getFullPageApps;
}
