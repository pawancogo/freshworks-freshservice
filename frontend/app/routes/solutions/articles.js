import Route from '@ember/routing/route';
import { inject as service } from '@ember/service';

export default class ArticlesRoute extends Route {
	@service solutions;

	afterModel(model, transition) {
		if (transition.targetName === "solutions.articles.index") {
			this.transitionTo('solutions.index.all_articles', (this.solutions.isDefaultLanguage)? 'all_articles' : 'untranslated');
		}
	}
}
