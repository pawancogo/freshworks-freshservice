import { setProperties, set } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, settled, clearRender } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import Article from 'freshservice/tests/pages/components/module-solutions/article';

const MULTILINGUAL_ACCOUNT = {
	features: ['kbase_multilingual', 'solution_approvals'],
	temp_features: ['mee_article_lifecycle'],
	scoped_privileges: {
		0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'],
		1: [],
		2: [],
		3: []
	}
};

/** Shared intl for renew modal + ArticleProperties shell (status badge / ArticleLanguages). */
function translationsRenewAndShell() {
	return {
		fs: {
			errors: {
				something_went_wrong: 'Something went wrong.'
			},
			solutions: {
				article: {
					outdated: 'Outdated',
					renew_review_modal_title: 'Renew review date',
					renew_review_modal_body: 'Modal body.',
					next_review_date_label: 'Next review date',
					confirm_and_renew: 'Confirm and renew',
					renew_review_success: 'Review date renewed.'
				}
			},
			common: {
				published: 'Published',
				cancel: 'Cancel',
				placeholders: {
					date: 'Select date'
				}
			}
		}
	};
}

/** Plain model: supports `set` but has no ED `changedAttributes` (revert guard tests). */
function plainArticleModel() {
	return {
		reviewDate: new Date('2025-06-01T12:00:00'),
		set(key, val) {
			this[key] = val;
		}
	};
}

module('Integration | Component | module-solutions/article-show/article-properties/article-renew-review-modal', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, translationsRenewAndShell());

	hooks.beforeEach(async function () {
		this.sinon = getSinonContext();
		this.server.loadFixtures('categories', 'folders', 'articles');
		this.store = this.owner.lookup('service:store');
		this.solutions = this.owner.lookup('service:solutions');
		stubCurrentUser(MULTILINGUAL_ACCOUNT);
		stubCurrentAccount({ ...MULTILINGUAL_ACCOUNT });

		this.article = await this.store.findRecord('article', 37);
		await this.article.reload();

		this.childArticle = await this.store.findRecord('article', 38);
		this.hasApprovalConfig = true;
		this.showExpiredReviewBanner = false;

		set(this, 'onClose', this.sinon.stub());
	});

	function setArticleShowContext(context, article, extra = {}) {
		setProperties(context, {
			model: article,
			parentArticle: context.childArticle,
			hasApprovalConfig: context.hasApprovalConfig,
			'solutions.model': article,
			'solutions.supportedLang': ['fr'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'en',
			...extra
		});
	}

	/** Expired article + ArticleProperties context + optional flash message spies (repeat setup for renew-banner integration tests). */
	function setupExpiredRenewBannerFlow(context, { spySuccess = false, spyDanger = false } = {}) {
		context.article.set('expired', true);
		setArticleShowContext(context, context.article, { showExpiredReviewBanner: true });
		const flashMessages = context.owner.lookup('service:flashMessages');
		const spies = {};
		if (spySuccess) {
			spies.successSpy = context.sinon.spy(flashMessages, 'success');
		}
		if (spyDanger) {
			spies.dangerSpy = context.sinon.spy(flashMessages, 'danger');
		}
		return spies;
	}

	async function renderArticleProperties() {
		return render(hbs`
			<div id="outdate-update-container"></div>
			<ModuleSolutions::ArticleShow::ArticleProperties
				@model={{model}}
				@parentArticle={{parentArticle}}
				@hasApprovalConfig={{hasApprovalConfig}}
				@showExpiredReviewBanner={{this.showExpiredReviewBanner}}
			/>
		`);
	}

	/** After `renderArticleProperties`, opens the renew modal from the expired-banner link and settles. */
	async function openRenewModalFromExpiredBanner(reviewRenewal = Article.showPage.reviewExpiredRenewal) {
		await reviewRenewal.clickRenewLink();
		await settled();
	}

	test('Should run closeAction when dismiss is called and model has no changedAttributes', async function (assert) {
		set(this, 'fakeModel', plainArticleModel());
		set(this, 'toggleModal', true);

		await render(hbs`
			<ModuleSolutions::ArticleShow::ArticleRenewReviewModal
				@toggleModal={{this.toggleModal}}
				@model={{this.fakeModel}}
				@closeAction={{this.onClose}}
			/>
		`);

		await Article.showPage.reviewExpiredRenewal.clickRenewModalCancel();

		assert.ok(this.onClose.calledOnce, 'closeAction runs after revert early-return');
	});

	test('Should run revert guard when model has no changedAttributes', async function (assert) {
		set(this, 'fakeModel', plainArticleModel());
		set(this, 'toggleModal', true);

		await render(hbs`
			<ModuleSolutions::ArticleShow::ArticleRenewReviewModal
				@toggleModal={{this.toggleModal}}
				@model={{this.fakeModel}}
				@closeAction={{this.onClose}}
			/>
		`);

		await clearRender();

		assert.ok(true, 'clearRender teardown completed without throwing');
	});

	test('Should show review-expired banner and open renew review modal when renew link is clicked | TC-61823980 | TC-61823981', async function (assert) {
		setupExpiredRenewBannerFlow(this);

		await renderArticleProperties();
		const reviewRenewal = Article.showPage.reviewExpiredRenewal;
		assert.ok(reviewRenewal.bannerExists, 'review expired banner is visible');
		assert.ok(reviewRenewal.renewLinkExists, 'renew link is visible');

		await openRenewModalFromExpiredBanner();
		assert.ok(reviewRenewal.renewReviewModalExists, 'renew review modal is visible');
		assert.ok(reviewRenewal.renewReviewDateInputExists, 'renew review date field is visible');
	});

	test('Should show renew review modal title, confirm action, and date field when renew link is clicked | TC-61823981', async function (assert) {
		setupExpiredRenewBannerFlow(this);

		await renderArticleProperties();
		await openRenewModalFromExpiredBanner();
		const reviewRenewal = Article.showPage.reviewExpiredRenewal;

		assert.equal(reviewRenewal.renewModalSubmitLabel, 'Confirm and renew', 'should show fs.solutions.article.confirm_and_renew');
		assert.ok(reviewRenewal.renewReviewDateInputExists, 'date field is present');
	});

	test('Should restore prior review date and close renew review modal when cancel is clicked | TC-61823982', async function (assert) {
		const priorReviewDate = this.article.get('reviewDate');
		setupExpiredRenewBannerFlow(this);

		await renderArticleProperties();
		await openRenewModalFromExpiredBanner();

		const reviewRenewal = Article.showPage.reviewExpiredRenewal;
		await reviewRenewal.clickRenewModalCancel();
		await settled();
		assert.notOk(reviewRenewal.renewReviewModalExists, 'should close after cancel');
		assert.equal(this.article.get('reviewDate'), priorReviewDate, 'should restore review date after cancel');
	});

	test('Should save article, show success toast, and close renew review modal when submit is clicked | TC-61823983 | TC-61823984', async function (assert) {
		const { successSpy } = setupExpiredRenewBannerFlow(this, { spySuccess: true });

		await renderArticleProperties();
		await openRenewModalFromExpiredBanner();
		const reviewRenewal = Article.showPage.reviewExpiredRenewal;
		await reviewRenewal.clickRenewModalSubmit();
		await settled();

		assert.ok(successSpy.calledOnce, 'success toast is shown');
		assert.equal(
			successSpy.firstCall.args[0],
			'Review date renewed.',
			'should use fs.solutions.article.renew_review_success'
		);
		assert.notOk(reviewRenewal.renewReviewModalExists, 'should close after save');
	});

	test('Should save article with null review date, show success toast, and close modal when submitted with cleared date', async function (assert) {
		const { successSpy } = setupExpiredRenewBannerFlow(this, { spySuccess: true });

		await renderArticleProperties();
		await openRenewModalFromExpiredBanner();

		this.article.set('reviewDate', null);

		const reviewRenewal = Article.showPage.reviewExpiredRenewal;
		await reviewRenewal.clickRenewModalSubmit();
		await settled();

		assert.ok(successSpy.calledOnce, 'success toast is shown after saving with null review date');
		assert.equal(
			successSpy.firstCall.args[0],
			'Review date renewed.',
			'should use fs.solutions.article.renew_review_success'
		);
		assert.notOk(reviewRenewal.renewReviewModalExists, 'should close after save');
	});

	test('Should rollback review date, flash generic error via danger, and leave modal open when renew save fails', async function (assert) {
		const priorReviewDate = this.article.get('reviewDate');
		const { dangerSpy } = setupExpiredRenewBannerFlow(this, { spyDanger: true });

		await renderArticleProperties();
		await openRenewModalFromExpiredBanner();

		this.sinon.stub(this.article, 'save').rejects({
			errors: [{ detail: 'Review date could not be updated.' }]
		});

		const reviewRenewal = Article.showPage.reviewExpiredRenewal;
		await reviewRenewal.clickRenewModalSubmit();
		await settled();

		assert.ok(dangerSpy.calledOnce, 'should show danger toast when save rejects');
		assert.equal(
			dangerSpy.firstCall.args[0],
			'Something went wrong.',
			'should show the something_went_wrong message regardless of API error detail'
		);
		assert.equal(
			this.article.get('reviewDate'),
			priorReviewDate,
			'should restore review date after failed save'
		);
		assert.ok(reviewRenewal.renewReviewModalExists, 'should stay open on error');
	});

	test('Should show generic intl message when submit is clicked and save fails without API detail', async function (assert) {
		const { dangerSpy } = setupExpiredRenewBannerFlow(this, { spyDanger: true });

		await renderArticleProperties();
		await openRenewModalFromExpiredBanner();

		this.sinon.stub(this.article, 'save').rejects({});

		await Article.showPage.reviewExpiredRenewal.clickRenewModalSubmit();
		await settled();

		assert.ok(dangerSpy.calledOnce);
		assert.equal(dangerSpy.firstCall.args[0], 'Something went wrong.', 'should fall back to fs.errors.something_went_wrong');
	});

	test('Should have submit button enabled when review date is pre-filled on modal open', async function (assert) {
		set(this, 'fakeModel', plainArticleModel());
		set(this, 'toggleModal', true);

		await render(hbs`
			<ModuleSolutions::ArticleShow::ArticleRenewReviewModal
				@toggleModal={{this.toggleModal}}
				@model={{this.fakeModel}}
				@closeAction={{this.onClose}}
			/>
		`);

		assert.notOk(Article.showPage.reviewExpiredRenewal.isRenewModalSubmitDisabled, 'Submit is enabled when a default review date is pre-filled by setupDateFieldDefaults');
	});

	test('Should not mutate article reviewDate when modal is dismissed without saving', async function (assert) {
		const originalDate = new Date('2025-06-01T12:00:00');
		set(this, 'fakeModel', {
			reviewDate: originalDate,
			set(key, val) { this[key] = val; }
		});
		set(this, 'toggleModal', true);

		await render(hbs`
			<ModuleSolutions::ArticleShow::ArticleRenewReviewModal
				@toggleModal={{this.toggleModal}}
				@model={{this.fakeModel}}
				@closeAction={{this.onClose}}
			/>
		`);

		await Article.showPage.reviewExpiredRenewal.clickRenewModalCancel();

		assert.equal(this.fakeModel.reviewDate, originalDate, 'article reviewDate is not mutated when modal is dismissed without saving');
		assert.ok(this.onClose.calledOnce, 'closeAction is called on dismiss');
	});
});
