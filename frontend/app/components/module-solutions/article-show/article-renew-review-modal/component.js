import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { helpdeskDateFormats } from 'freshservice/constants/date-time';

const MIN_REVIEW_DATE_OFFSET_DAYS = 1;
const DEFAULT_REVIEW_DATE_YEARS = 1;

export default class ArticleRenewReviewModal extends Component {
	@service intl;
	@service flashMessages;
	@service currentAccount;
	@service moment;

	renewReviewDateFieldOptions;

	@tracked reviewDateValue = null;

	constructor() {
		super(...arguments);
		this.setupDateFieldDefaults();
	}

	get article() {
		return this.args.model;
	}

	get isSubmitDisabled() {
		return this.confirmRenewReview.isRunning || !this.reviewDateValue;
	}

	setupDateFieldDefaults() {
		const now = this.moment.moment();
		const minDate = now.clone().add(MIN_REVIEW_DATE_OFFSET_DAYS, 'day').startOf('day');

		this.renewReviewDateFieldOptions = {
			dateFormat: helpdeskDateFormats[this.currentAccount.dateFormat],
			allowClear: true,
			minDate
		};

		this.reviewDateValue = now.clone().add(DEFAULT_REVIEW_DATE_YEARS, 'year').startOf('day').toDate();
	}

	@action
	dismiss() {
		this.args.closeAction();
	}

	@(task(function* () {
		const article = this.article;
		article.set('reviewDate', this.reviewDateValue);
		let res = null;
		try {
			res = yield article.save();
		} catch (err) {
			article.rollbackAttributes();
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}

		if (res) {
			this.flashMessages.success(this.intl.t('fs.solutions.article.renew_review_success'));
			this.dismiss();
		}
	}).drop()) confirmRenewReview;
}
