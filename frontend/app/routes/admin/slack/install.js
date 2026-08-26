import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
export default class SlackInstallRoute extends Route{
	@service intl;
	@service currentAccount;

	model() {
		return this.modelFor('admin.slack');
	}

	setupController(controller, model) {
		super.setupController(controller, model);
		controller.set('model', model);
	}
}
