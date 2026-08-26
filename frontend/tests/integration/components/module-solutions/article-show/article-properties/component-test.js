import { setProperties } from '@ember/object';
import { module, test, skip } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import Article from 'freshservice/tests/pages/components/module-solutions/article';

const MULTILINGUAL_ACCOUNT = {
	features: ["kbase_multilingual", "solution_approvals"],
	temp_features: ['mee_article_lifecycle'],
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
};

module('Integration | Component | module-solutions/article-show/article-properties', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
		fs: {
			solutions: {
				article: {
					outdated: 'Outdated',
					review_expired_alert: 'Review expired.',
					renew_article: 'Renew article'
				}
			},
			common: {
				published: 'Published',
				in_review: 'In review',
				edits_suggested: 'Edits suggested',
				approved: 'Approved'
			}
		}
	});

	hooks.beforeEach(async function() {
		this.sinon = getSinonContext();
		this.server.loadFixtures('categories', 'folders', 'articles');
		this.store = this.owner.lookup('service:store');
		this.solutions = this.owner.lookup('service:solutions');
		stubCurrentUser(MULTILINGUAL_ACCOUNT);
		stubCurrentAccount({ ...MULTILINGUAL_ACCOUNT });

		this.article = await this.store.findRecord('article', 37);

		this.articleWitoutVersion = await this.store.findRecord('article', 36);
		this.router = this.owner.lookup('service:router');
		this.childArticle = await this.store.findRecord('article', 38);
		this.hasApprovalConfig = true;
		this.showExpiredReviewBanner = false;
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

	async function renderComponent() {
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

	test('Should show view version text when conditions are met', async function(assert) {
		setArticleShowContext(this, this.article);

		await renderComponent();
		assert.ok(Article.showPage.properties.version, 'Should display view version link');
	});

	test('Should show review-expired banner and renew link when article is expired', async function(assert) {
		this.article.set('expired', true);
		setArticleShowContext(this, this.article, { showExpiredReviewBanner: true });

		await renderComponent();

		const reviewRenewal = Article.showPage.reviewExpiredRenewal;
		assert.ok(reviewRenewal.bannerExists, 'review expired banner is visible');
		assert.ok(reviewRenewal.renewLinkExists, 'renew link is visible');
	});

	test('Should show In review, Edits suggested, and Approved lifecycle status on article properties | TC-61823929 | TC-61823930 | TC-61823931', async function(assert) {
		const cases = [
			{ status: 3, expected: 'In review' },
			{ status: 4, expected: 'Edits suggested' },
			{ status: 5, expected: 'Approved' }
		];

		assert.expect(cases.length);

		for (const { status, expected } of cases) {
			this.article.set('status', status);
			setArticleShowContext(this, this.article);
			await renderComponent();
			assert.equal(Article.showPage.properties.status.trim(), expected, `should display ${expected} for status id ${status}`);
		}
	});

	skip('Should show no version text when conditions are met', async function(assert) {
		setArticleShowContext(this, this.articleWitoutVersion);

		await renderComponent();
		assert.ok(Article.showPage.properties.noVersion, 'Should display no version link');
	});
});
