import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';
import RSVP from 'rsvp';
import { action } from '@ember/object';

export default class EditRoute extends Route {
	@service flashMessages;
	@service intl;
	@service solutions;
	@service('sockets.solution-article-rts') solutionArticleRTS;

	beforeModel() {
		if (!this.currentUser.hasAbility('publish_solution')) {
			this.transitionTo('solutions.index.all_articles', 'all_articles');
			this.flashMessages.info(this.intl.t('fs.errors.not_allowed'));
		}

		this.initRTS();
	}

	initRTS(){
		this.solutionArticleRTS.initializeRTSConnection();
	}

	model(params) {
		let article = this.store.findRecord('article', params.article_id, { reload: true }).catch((e) => {

			if (e.errors && e.errors[0].status === '500') {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				this.transitionTo('solutions.index.all_articles', 'all_articles');
			} else {
				this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
				this.transitionTo('solutions.index.all_articles', 'all_articles');
			}

		});
		let parentArticle = article.then(article => {
			return article.get('parent');
		});
		return RSVP.hashSettled({ article, parentArticle }).then((res) => {
			return RSVP.hash({
				article: res.article.value,
				parentArticle: res.parentArticle.value
			});
		})
	}

	afterModel(model, transition) {
		if (model.article.deleted) {
			this.flashMessages.info(this.intl.t('fs.errors.not_allowed_to_perform_action'));
			this.transitionTo('solutions.articles.show', model.article.id);
			return;
		}
		if(this.solutions.hasMultiLingual && (model.article.language !== transition.to.queryParams.language)) {
			this.transitionTo('solutions.articles.edit', {
				queryParams:{
					language: model.article.language,
				}
			});
		}
	}

	@action
	willTransition(transition) {

		if (this.solutions.isFreddyGeneratingTheArticle) {
			if(!confirm(this.intl.t('fs.solutions.article.freddy_article_generator.leave_page_confirmation'))) {
				transition.abort();
				return;
			}
		}

		if (this.currentModel.article.hasDirtyAttributes) {
			this.currentModel.article.rollbackAttributes();
		}
		this.solutionArticleRTS.closeRTSConnection();
		return true;
	}
}
