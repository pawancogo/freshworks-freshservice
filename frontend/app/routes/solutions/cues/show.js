import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import { CUE_TICKETS_TABLE_API } from 'freshservice/constants/solutions/knowledge-cue';
export default class IndexRoute extends Route {
	@service fetch;
	@service flashMessages;
	@service intl;
	@service router;

	beforeModel() {
		if (!this.currentAccount.hasFeature('kbase_insights_onboard')) {
			if (this.currentAccount.kbaseInsightsPageVisible && this.currentAccount.hasKbaseInsightsConfig) {
				this.transitionTo('knowledge-insights.index');
			} else {
				this.transitionTo('solutions.index.insights');
			}
		}
	}

	model(params, transition) {
		let route = transition.to;
		let isAssigned = route.queryParams.assigned === 'true';
		const CUE_API = `${CUE_TICKETS_TABLE_API}/${params.cue_id}?assigned=${isAssigned}`;
		return this.fetch
			.request(CUE_API, {
				method: 'GET',
			})
			.then((response) => {
				return {
					knowledge_cue: response.knowledge_cue,
					isAssigned: isAssigned,
				};
			})
			.catch(() => {
				if (this.currentAccount.kbaseInsightsPageVisible && this.currentAccount.hasKbaseInsightsConfig) {
					this.transitionTo('knowledge-insights.index');
				}
				else { 
					this.transitionTo('solutions.index.insights');
				}
				this.flashMessages.danger(
					this.intl.t('fs.errors.something_went_wrong')
				);
			});
	}
}
