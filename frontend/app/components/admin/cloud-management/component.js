import Component from "@glimmer/component";
import {inject as service} from '@ember/service';
import { setProperties } from '@ember/object';
import { task } from 'ember-concurrency';
import { action } from "@ember/object";
import { cached, tracked } from '@glimmer/tracking';
import { DESC_LIMIT, CM_ARTICLE_LIST, CATEGORY_COLLECTION_MAP, LEARN_MORE_LINK } from "freshservice/constants/admin/cloud-management";
import {MODULE_URLS} from 'freshservice/utils/common';
import { EMBER_MODULE_URLS } from "freshservice/utils/common";
import { GALLERY_FRAME_ID } from "freshservice/constants/admin/marketplace";

class CloudManagmentAppGallery {
	@tracked cloudDiscovery = {};
	@tracked cloudOrchestration = {};
}

export default class AdminCloudManagementComponent extends Component {
	@service intl;
	@service currentUser;
	@service currentAccount;
	@service marketplaceAdapter;
	@service fetch;
	@tracked appGallery = new CloudManagmentAppGallery();
	@tracked galleryAppView = false;
	@tracked hasDepCloudAsset = false;
	selectedMarketPlaceApp;
	translationSuffix = {
		cloudDiscovery: 'cloud_discovery',
		cloudOrchestration: 'cloud_orchestration'
	}
	articleList = CM_ARTICLE_LIST;
	descLimit = DESC_LIMIT;
	adminHomeUrl = `/${MODULE_URLS.admin_home}`;
	marketplaceGallery = `/${EMBER_MODULE_URLS.marketplace_gallery}`;
	learnMoreLink = LEARN_MORE_LINK;

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.cloud_management.title"),
				testId: 'cloud-management-title'
			}
		];
	}

	constructor() {
		super(...arguments);
		this.loadMktApps.perform();
		this.loadMetaData.perform();
	}
	
	@cached
	get categoryList() {
		const categories = [];
		/* eslint-disable no-unused-vars */
		for ( const category in this.appGallery ) {
			categories.push(category);
		}
		return categories;
	}

	@(task(function*() {
		yield this.fetch.request('admin/discovery-hub/meta-data').then(data => {
			this.hasDepCloudAsset = data.deprecated_cloud_assets_present;
		});
	})) loadMetaData;

	@(task(function*() {
		yield this.marketplaceAdapter.initializeMarketplaceManager({
			page: 'cloudManagementAdmin', frameId: GALLERY_FRAME_ID
		});
		this.categoryList.map(async category => {
			const data = await this.marketplaceAdapter.marketplaceManager.getCollections({name: CATEGORY_COLLECTION_MAP[category], include: 'installed'});
			data.apps = data?.apps?.map(app => {
				app.logoImg = (
					app.cover_arts?.[0]?.resolutions?.thumb2x?.url ||
					app.cover_arts?.[0]?.resolutions?.thumb?.url
				);
				return app;
			});
			data.finishedLoading = true;
			this.appGallery[category] = data;
		});
	})) loadMktApps;

	@action
	handleClick(app) {
		this.selectedMarketPlaceApp = app;
		if(app.update_url){
			this.args?.toggleMkpApp(this.selectedMarketPlaceApp, this.onAppInstall);
		}else{
			this.galleryAppView = true;
		}
	}

	@action
	beforeGalleryLoad() {
		this.args?.toggleMkpApp(this.selectedMarketPlaceApp, this.onAppInstall);
	}

	@action
	onAppInstall() {
		this.categoryList.forEach(category => {
			this.appGallery[category].apps.forEach(app => {
				if ( app.id === this.selectedMarketPlaceApp.id ) {
					setProperties(app, {
						installed: true,
						enabled: true
					});
				}
			});
		});
	}

}
