import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import RSVP from 'rsvp';

export default class ShowRoute extends Route {
	@service flashMessages;
	@service store;
	@service solutions;

	model(params) {
		let article = this.store.findRecord('article', params.article_id, { reload: true });
		let parentArticle = article.then(article => {
			return article.get('parent');
		});
		let folder = article.then(article => {
			return article.get('folder');
		}).catch(e => {
			if (e.errors && e.errors[0].status === '500') {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				this.transitionTo('solutions.index.all_articles', 'all_articles');
			} else {
				this.transitionTo('solutions.index.all_articles', 'all_articles');
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			}
		});
		return RSVP.hashSettled({ article, folder, parentArticle }).then((res) => {
			return RSVP.hash({
				article: res.article.value,
				folder: res.folder.value,
				parentArticle: res.parentArticle.value
			});

		})
	}

	afterModel(model, transition) {
		if (this.solutions.hasMultiLingual && (model.article.language !== transition.to.queryParams.language)) {
			this.transitionTo('solutions.articles.show', {
				queryParams: {
					language: model.article.language,
				}
			});
		}
	}
}
