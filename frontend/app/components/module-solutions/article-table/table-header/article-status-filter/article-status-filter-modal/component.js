import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { REVIEW_DATE_STATUS_OPTIONS, ALL_ARTICLES_REVIEW_VALUE } from 'freshservice/constants/solutions/article';
import { buildArticleStatusFilterModalFormSchema } from 'freshservice/constants/solutions/article-status-filter-modal';
import translatePaths from 'freshservice/utils/translate-path-value';



class ArticleStatusFilterFormModel {
	/** Mirrors `name` in `article-status-filter-modal.js` schema (`status`, `reviewDate`). */
	@tracked status;
	@tracked reviewDate;

	constructor({ status = [], reviewDate = ALL_ARTICLES_REVIEW_VALUE } = {}) {
		this.status = status;
		this.reviewDate = reviewDate;
	}
}

export default class ArticleStatusFilterModal extends Component {
	@service router;
	@service intl;

	formSchema;
	filterModel;

	constructor() {
		super(...arguments);
		this.formSchema = translatePaths(buildArticleStatusFilterModalFormSchema(), this.intl);
		this.filterModel = new ArticleStatusFilterFormModel({
			status: this.parseInitialStatusIds(),
			reviewDate: this.parseInitialReviewDateStatusValue()
		});
	}

	parseInitialStatusIds() {
		const statusParam =
			this.args.urlStatusParam ?? this.router.currentRoute?.queryParams?.status;
		if (!statusParam) {
			return [];
		}
		return String(statusParam)
			.split(',')
			.map((segment) => Number(segment.trim()))
			.filter((statusId) => !Number.isNaN(statusId));
	}

	parseInitialReviewDateStatusValue() {
		const param =
			this.args.urlReviewDateStatusParam ?? this.router.currentRoute?.queryParams?.review_status;
		if (!param) {
			return;
		}
		const match = REVIEW_DATE_STATUS_OPTIONS.find((opt) => opt.value === param);
		return match ? match.value : null;
	}

	get showResetButton() {
		const statusIds = this.filterModel.status ?? [];
		const reviewDateValue = this.filterModel.reviewDate;
		const hasStatusFilter = statusIds.length > 0;
		const hasReviewDateFilter = Boolean(reviewDateValue);
		return hasStatusFilter || hasReviewDateFilter;
	}

	@action
	applyFilter() {
		const statusIds = [...(this.filterModel.status ?? [])];
		const nextQueryParams = {
			...this.router.currentRoute?.queryParams,
			page: 1,
			status: statusIds.length > 0 ? statusIds.join(',') : null,
			review_status: this.filterModel.reviewDate || null
		};

		this.router.transitionTo(this.router.currentRouteName, { queryParams: nextQueryParams });
		this.args.onClose();
	}

	@action
	resetFilter() {
		this.filterModel.status = [];
		this.filterModel.reviewDate = ALL_ARTICLES_REVIEW_VALUE;
	}

	@action
	cancelFilter() {
		this.args.onClose();
	}
}
