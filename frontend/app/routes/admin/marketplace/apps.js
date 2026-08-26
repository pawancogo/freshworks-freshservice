import Route from '@ember/routing/route';
import { inject as service } from "@ember/service";
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';
import { action } from '@ember/object';
import { set, get } from '@ember/object';
import {
	GALLERY_FRAME_ID
 } from 'freshservice/constants/admin/marketplace';
 const GALLERY_PREREQUISITE_URL = "gallery_v2_prerequisites/update_cache";

export default class GalleryRouter extends Route {
  @service marketplaceAdapter;
	@service currentAccount;
	@service flashMessages;
  @service router;
	@service fetch;
	@service intl;

	url = null;

	queryParams={
		err_type:{}
	}

	beforeModel() {
		this.fetch.request(GALLERY_PREREQUISITE_URL, {
			method: 'PUT'
		});
	}

	model(params, transition) {
		this.url = transition.intent.url;
		return this.marketplaceAdapter.initializeMarketplaceManager({
			frameId: GALLERY_FRAME_ID
		});
	}

	setupController(controller, model) {
		super.setupController(controller, model);
		controller.set('adminRoute', ADMIN_ROUTE);
		if(this.url) {
			//Used to handle redirect url from oauth native apps
			//eg url -> https://freshworld-hydra6.freshgenie.com/a/admin/marketplace/gallery/rd/integations/new/slack
			//will be parsed and required frame url will be constructed as /integations/new/slack
			const frameUrl = this.url.split('/rd')[1];
			if (frameUrl) {
				set(controller, 'frameUrl', frameUrl);
				get(this,'router').transitionTo('admin.marketplace.apps');
			}
		}

		set(controller, 'activeTab', 'apps');
		set(controller, 'refreshRoute', this.refreshRoute);

	}

    @action
	refreshRoute() {
		this.refresh();
	}

	resetController(controller) {
		controller.removeListners();
		set(controller, 'frameUrl', null);
	}

	afterModel(model, transition){
		const {queryParams} = transition.to;

		if(queryParams.err_msg && this.intl.exists(`fs.marketplace.errors.${queryParams.err_msg}`)){
			this.flashMessages.danger(this.intl.t(`fs.marketplace.errors.${queryParams.err_msg}`));
		}
	}

}
