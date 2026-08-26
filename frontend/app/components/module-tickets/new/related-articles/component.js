import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

import { URLS } from 'freshservice/constants/search';
import { RELATED_ARTICLES_WIDGET_ID } from 'freshservice/constants/widgets-sidebar/tickets/new-ticket';
import { hookDynamicBannerBasedCalc } from 'freshservice/utils/common';

export default class RelatedArticlesComponent extends Component {
	relatedArticlesWidgetId = RELATED_ARTICLES_WIDGET_ID;

	@service intl;
	@service announcer;

	get searchResultUrl() {
		return this.intl.formatMessage(URLS.SOLUTION_ARTICLES_SEARCH_PAGE, {
			searchTerm: this.args.searchTerm
		});
  }

	@action
	onSectionLoad() {
		hookDynamicBannerBasedCalc([{ el: document.querySelector('.page-sidebar'), setElmCustomProperty: 'height' }]);
	}

	@action
	announceUpdatedArticlesCount() {
		let message = '';
		if (!this.args.renderEmptyState) {
			const articles = this.args.articles;
			message = articles?.length ? this.intl.t('fs.tickets.articles.related_articles_live_count', { count: articles.length }) : this.intl.t('fs.tickets.articles.no_articles_found');
		}

		message && this.announcer.a(message);
	}
}
