import Route from "@ember/routing/route";
import { inject as service } from '@ember/service';

export default class ArticleTemplatesRoute extends Route {
	@service currentAccount;

	beforeModel() {
		if (!this.currentAccount.hasTempFeature('mee_article_templates')) {
			this.transitionTo('solutions.index.all_articles', 'all_articles');
		}
	}
}
