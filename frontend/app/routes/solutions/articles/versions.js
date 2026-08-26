import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import RSVP from 'rsvp';

export default class ShowRoute extends Route {
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;
	@service store;

	beforeModel(transition) {
		if (!this.currentUser.hasAbility('publish_solution')) {
			transition.abort();
			this.transitionTo('solutions.articles.show', transition.to.params.article_id);
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
		}
	}

	async model(params) {
		try {
			return await RSVP.hash({
				article: this.store.findRecord('article', params.article_id),
				version: params.version_id && this.store.findRecord(
					'article-version',
					params.version_id
				)
			});
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			this.transitionTo('solutions.articles.show', params.article_id);
		}
	}

	resetController(controller, isExiting) {
		if (isExiting) {
			controller.set('version_id', null);
		}
	}
}
