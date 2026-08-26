import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { RECOMMENDED_FEATURES } from 'freshservice/constants/admin/recommended-for-you';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class AdminRecommendedComponent extends Component {
	@service currentAccount;
	@service router;
    @service intl;

	redirectWsId = this.currentAccount.isSingleWsMode ? PRIMARY_WORKSPACE_DISPLAY_ID : GLOBAL_WORKSPACE_DISPLAY_ID;
	completedTopic = localStorage.getItem('topic_complete') ? JSON.parse(localStorage.getItem('topic_complete')) : {};
	recommendedFeatures = RECOMMENDED_FEATURES;
	linkPrefix = '/ws/' + this.redirectWsId;

	moduleData = {
			automate_tasks: !this.currentAccount.hasWorkflowsData,
			mitigate_risks: !this.currentAccount.hasChangesData,
			solution_articles: !this.currentAccount.hasTicketsData
	};

	constructor() {
		super(...arguments);
		if (this.currentAccount.hasTempFeature('personalized_onboarding')) {
			return this.router.transitionTo('dashboard');
		}
	}

	get breadcrumbs() {
		return [
			{
				title: this.intl.t("recommended_for_you.title"),
				testId: "recommended-for-you"
			}
		];
	}

}
