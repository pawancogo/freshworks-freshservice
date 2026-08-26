import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class SolutionsIndexTrashRoute extends Route {
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;

	model() {
		// ⛔ Prevent parent model from running
		return {};
	}

	beforeModel() {
		const canAccessTrash =
			this.currentAccount.hasTempFeature('er_solution_soft_delete') &&
			this.currentUser.hasAbilities(['view_solutions']);

		if (!canAccessTrash) {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			this.transitionTo('solutions.index.all_articles', 'all_articles');
		}
	}

	setupController(controller, model) {
		super.setupController(controller, model);
		controller.normalizeQueryParams();
	}
}
