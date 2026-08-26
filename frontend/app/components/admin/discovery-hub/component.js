import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { PLAN_TYPE, DISCOVERY_HUB_SOLUTION_ARTICLE, DISC_CUSTOMER_TYPES } from 'freshservice/constants/admin/discovery-hub';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';

export default class AdminDiscoveryHubComponent extends Component {
	@service currentAccount;
	@service currentUser;
	@service fetch;
	@service intl;
	@service flashMessages;

	@tracked showStepsToConfigure = false;
	@tracked currentStep = 0;
	@tracked isNewItamUser = false;
	@tracked hasDepCloudAsset = false;
	planType = PLAN_TYPE;
	discoveryHubSolutionArticle = DISCOVERY_HUB_SOLUTION_ARTICLE;

	constructor() {
		super(...arguments);
		this.loadMetaData.perform();
	}

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t("fs.discovery_hub.title"),
				testId: 'discovery-hub-title'
			}
		];
	}

	get isBasicPlan() {
		return this.userType === DISC_CUSTOMER_TYPES.EXIS_BASIC_USER;
	}

	get isAdvancedPlan() {
		return this.userType === DISC_CUSTOMER_TYPES.EXIS_ADVAN_USER;
	}

	get userType() {
		// if the user has opted for advanced - (basic: configure or take me there) (advanced: Take me there -> Device42 mkp page)
		if(this.currentAccount.hasTempFeature('itam_advanced')) {
			return DISC_CUSTOMER_TYPES.EXIS_ADVAN_USER;
		}
		// If the user has not subscribed to ITAM - (basic: configure or take me there) (advanced: steps to configure, connect with specialist)
		else if(this.currentAccount.subscription.account_in_trail || this.isNewItamUser) {
			return DISC_CUSTOMER_TYPES.ITAM_NEW_USER;
		}
		// hybrid user (remove the plan info fills - current plan / recommended)
		else if(this.currentAccount.hasTempFeature('itam_hybrid_discovery')) {
			return DISC_CUSTOMER_TYPES.HYBRID_USER;
		}
		// if the user is subscribed to basic - (basic: configure or take me there) (advanced: only connect with specialist)
		return DISC_CUSTOMER_TYPES.EXIS_BASIC_USER;
	}


	@(task(function*() {
		yield this.fetch.request('admin/discovery-hub/meta-data').then(data => {
			this.isNewItamUser = !data.used_basic_discovery;
			this.hasDepCloudAsset = data.deprecated_cloud_assets_present;
		});
	})) loadMetaData;
	
	@action
	toggleStepsToConfigure() {
		if(this.userType === DISC_CUSTOMER_TYPES.EXIS_ADVAN_USER) {
			this.currentStep = 3;
		} else {
			this.currentStep = 0;
		}
		this.showStepsToConfigure = true;
	}
}
