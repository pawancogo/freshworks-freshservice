import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
export default class ArticleStatusFilter extends Component {
	@service router;
	@service currentAccount;

	@tracked articleStatusFilter = false;

	get showArticleStatusFilter() {
		return (this.currentAccount.hasTempFeature('mee_article_lifecycle'));
	}

	/** 1 = status only or review only; 2 = both. Missing params must not count */
	get urlQueryParams() {
		return this.router.currentRoute?.queryParams || {};
	}

	get articleStatusFilterAppliedCount() {
		const queryParams = this.urlQueryParams;
		const status = queryParams.status;
		const hasArticleStatusFilter = Boolean(status);
		const reviewParam = queryParams.review_status;
		const hasReviewDateFilter = Boolean(reviewParam);
		return [hasArticleStatusFilter, hasReviewDateFilter].filter(Boolean).length;
	}

	get isArticleStatusFilterApplied() {
		return this.articleStatusFilterAppliedCount > 0;
	}
}
