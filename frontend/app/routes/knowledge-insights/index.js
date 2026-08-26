import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { setModuleTab } from 'freshservice/utils/set-module-tab';

export default class IndexRoute extends Route {
	@service flashMessages;
	@service currentAccount;
	@service('freddy.addon') freddyAddons;

	queryParams = {
		view: {
			refreshModel: true
		}
	}

	beforeModel(transition) {
		let hasKbaseInsightsAccess = this.currentAccount.hasFeature('kbase_insights') && ((this.currentAccount.kbaseInsightsPageVisible && this.currentAccount.hasKbaseInsightsConfig) || this.currentAccount.hasFeature('kbase_insights_onboard'));
		if(!hasKbaseInsightsAccess) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('index');
		}
		this.freddyAddons.logMetricsApi.perform({ path: '/kb_insights/page_opened' });
		if(transition?.from) {
			setModuleTab(transition.targetName);
		}
	}
}
