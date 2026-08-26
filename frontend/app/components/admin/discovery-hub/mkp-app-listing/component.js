import Component from '@glimmer/component';
import { DESC_LIMIT, MKP_APP_CATEGORIES, DISCOVERY_HUB_PAGE } from 'freshservice/constants/admin/discovery-hub';
import { LEARN_MORE_LINK } from 'freshservice/constants/admin/cloud-management';
import { tracked, cached } from '@glimmer/tracking';
import translatePaths from 'freshservice/utils/translate-path-value';
import { inject as service } from '@ember/service';
import { GALLERY_FRAME_ID } from 'freshservice/constants/admin/marketplace';
import { task } from 'ember-concurrency';

class DiscoveryHubAppGallery {
	@tracked integrations = {};
	@tracked cloudDiscovery = {};
	@tracked sassDiscovery = {};
}

export default class AdminDiscoveryHubMkpAppListingComponent extends Component {
	@service marketplaceAdapter;
	@service fetch;

	@tracked mkpAppGallery = new DiscoveryHubAppGallery();
	@tracked galleryAppView = false;
	@service intl;

	descLimit = DESC_LIMIT;
	mkpAppCategories = MKP_APP_CATEGORIES;
	appCategoryList = Object.keys(MKP_APP_CATEGORIES);
	learnMoreLink = LEARN_MORE_LINK;

	constructor() {
		super(...arguments);
		translatePaths(MKP_APP_CATEGORIES, this.intl);
		this.loadMktApps.perform();
	}

	@cached
	get categoryList() {
		const categories = [];
		/* eslint-disable no-unused-vars */
		for ( const category in this.mkpAppGallery ) {
			categories.push(category);
		}
		return categories;
	}

	@(task(function*(collectionName) {
		const data = yield this.marketplaceAdapter.marketplaceManager.getCollections({ name: collectionName, include: 'installed' });
		data.apps = data?.apps?.map(app => {
			app.logoImg = (
				app.cover_arts?.[0]?.resolutions?.thumb2x?.url ||
				app.cover_arts?.[0]?.resolutions?.thumb?.url
			);
			return app;
		});
		return data.apps;
	})) fetchCollection;

	@(task(function*(selectedCategory) {
		if(this.mkpAppGallery[selectedCategory]?.finishedLoading) return;
		const collectionList = MKP_APP_CATEGORIES[selectedCategory].collectionList;
		if(collectionList.length > 1) {
			const sections = [];
			yield Promise.all(collectionList.map(async collectionName => {
				sections.push({
					collectionName,
					desc: MKP_APP_CATEGORIES[selectedCategory][collectionName],
					appList: await this.fetchCollection.perform(collectionName)
				});
			}));
			this.mkpAppGallery[selectedCategory] = {
				finishedLoading: true,
				multiSection: true,
				sections
			};
		} else {
			this.mkpAppGallery[selectedCategory] = {
				appList: yield this.fetchCollection.perform(collectionList[0]),
				finishedLoading: true
			}
		}
	})) loadCategory;

	@(task(function*() {
		yield this.marketplaceAdapter.initializeMarketplaceManager({ page: DISCOVERY_HUB_PAGE, frameId: GALLERY_FRAME_ID });
		this.loadCategory.perform(this.appCategoryList[0]);
	})) loadMktApps;

}
