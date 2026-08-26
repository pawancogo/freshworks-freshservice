import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class SurveysNewRoute extends Route {
	@service flashMessages;
	@service currentUser;
	@service currentAccount;

	beforeModel(transition) {
		const canCreateSurvey = this.currentUser.hasAbility('create_surveys', this.currentAccount.currentWorkspaceId);

		if(!canCreateSurvey) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));

			transition.abort();
			this.transitionTo('admin.surveys.index');
			return;
		}
	}
}
