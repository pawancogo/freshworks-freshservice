import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { openUrl } from 'freshservice/utils/common';
import { getURLFromTransitionInfo } from 'freshservice/utils/routes';
import { MIN_RECORDS_FOR_FULLPAGE_LOAD } from 'freshservice/constants/service-requests/common';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

export default class CatalogRequestItems extends Route {
	@service store;
	@service flashMessages;
	@service intl;
	@service marketplaceAdapter;
	@service router;
	@service currentUser;
	
	beforeModel() {
		this.marketplaceAdapter.clearMkpAdaterProperties();
	}

	activate() {
		this.router.one('routeWillChange', this._fullPageLoadForHeavyFormData.bind(this));		
	}

	_fullPageLoadForHeavyFormData(transition) {
		/** 
		 Constructing the url with the model and/or query params when navigating out of the heavy custom field / choices item
	
			LIMITATIONS:
				pjax navigation to non-ember page will not trigger this function and will still have the huge ember data within the browser memnory
				the page will reload when the user tries to get back to the ember page
		*/
		if (
			this.store.peekAll('choice').length +
				this.store.peekAll('custom-field').length >
			MIN_RECORDS_FOR_FULLPAGE_LOAD
		) {
			let transitionToURL = getURLFromTransitionInfo(
				transition.to,
				this.router
			);
			transition.abort();
			window.location.href = transitionToURL;
		}
	}

	model(params) {
		return this.store.findRecord('service-item', params.item_id, {
			reload: true, 
			adapterOptions: { preview: params.preview } 
		}).catch((e) => {
			this.error = true;
			if(!(e?.errors[0] && e.errors[0].ignoreMessage))
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.transitionTo('catalog.request-items.index',);
		});
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	resetController(controller, isExiting) {
		if (isExiting) {
			controller.set('preview', null);
		}
	}
}
