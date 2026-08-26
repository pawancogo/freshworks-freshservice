import Route from '@ember/routing/route';
import { inject as service } from '@ember/service'

export default class SurveysIndexRoute extends Route {
	@service flashMessages;
	@service currentAccount;
	@service ('survey-serv') surveyServService;

	beforeModel(transition) {
		// 1. Redirect to dashboard, if the account does not have base feature
		const hasSurveyServEnabled = this.currentAccount.hasTempFeature('csat_survey_serv');
		const hasSurveysPlanFeature = this.currentAccount.hasFeature('surveys');
		const canViewSurvey = this.currentUser.hasAbility('view_surveys', this.currentAccount.currentWorkspaceId);

		if(!hasSurveyServEnabled || !hasSurveysPlanFeature || !canViewSurvey) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));

			transition.abort();
			this.transitionTo('dashboard.index');
			return;
		}
	}

	activate() {
		this.surveyServService.setupSurveyServIframeEventListeners();
	}

	deactivate() {
		this.surveyServService.removeSurveyServIframeEventListeners();
	}
}
