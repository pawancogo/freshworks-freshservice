import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
export default class SharepointRoute extends Route {
	@service store;
	@service flashMessages;
	@service intl;

	queryParams={
		auth: {}
	}

	async model(){
		let flashErrorMsg = null;
		const sharePointConfig = await this.store.findAll('sharepoint-connector').catch(error=>{
			//*Checking environment variable to prevent updating window.top.location.href on Ember tests
			const status = error?.errors?.[0]?.status;

			if (status === '403') {
				flashErrorMsg = 'fs.marketplace.errors.sharepoint.feature_not_available';
			}
			return {};
		});

		if(!sharePointConfig?.firstObject){
			this.flashMessageAndRedirect(flashErrorMsg);
			return {};
		}

		return sharePointConfig.firstObject;
	}

	flashMessageAndRedirect(flashMsg, messageType = 'danger'){
		const message = this.intl.t(flashMsg ?? 'fs.errors.something_went_wrong');

		window.parent?.postMessage({
			action: 'load_marketplace_gallery',
			adminFlashes: [{
				type: messageType,
				message: message
			}]
		});
	}

	afterModel(model, transition){
		const { queryParams } = transition.to;

		if(queryParams.auth && queryParams.auth==='success'){
			this.flashMessages.success(this.intl.t('fs.federated.sharepoint.succesfully_authenticated_msg'))
		}
	}

}
