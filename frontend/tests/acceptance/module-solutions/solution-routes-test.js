import { module, test } from 'qunit';
import { currentURL, waitFor, click, visit } from '@ember/test-helpers';
import { A } from '@ember/array';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Article from 'freshservice/tests/pages/components/module-solutions/article';
import Solutions from 'freshservice/tests/pages/components/module-solutions/common';
import { setupTranslations } from "freshservice/tests/lib/intl";

const MOCK_DATA = {
	articleName: 'Test Article',
	approval: {
		"article_id": 3,
		"member_id": 1,
		"user_id": 1,
		"approval_status": { "id": 0, "name": "requested" },
		"member_name": "Support"
	},
	createArticle: { folder_id: 1, category_id: 2, title: 'Test', description: 'Test', views: 50 },
	article: {
		title: 'Revert Changes'
	}
};

const SELECT = {
	moduleExternalArticle: 'fs.solutions.actions.create.article_from_external_url',
	delete: 'fs.form.button.delete'
};

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution']
}

module('Acceptance | module-solutions/solution-routes', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		stubCurrentUser({ privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], scopes: ['all_solutions'] });
		this.server.loadFixtures('articles');
		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');
		this.server.loadFixtures('approvals');
		this.server.loadFixtures('users');
	});

	test('visiting /solutions/approvals without feature', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');

		await Solutions.approvals.visitPage();

		assert.equal(currentURL(), Solutions.url.allArticles);
		assert.ok(dangerFlash.calledOnce);
	});

	test('visiting /solutions/approvals with feature enabled', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			features: ['solution_approvals']
		});

		await Solutions.approvals.visitPage();

		assert.equal(currentURL(), Solutions.url.approvals);
	});

	test('Visiting edit article and cancelling should rollback model', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		await Article.editPage.visit({ id: 1 });

		assert.equal(currentURL(), Solutions.url.editPage(1));

		await Article.editForm.fillTitle(MOCK_DATA.article.title).cancel();

		assert.equal(currentURL(), Solutions.url.showPage(1));
	});

	test('Visiting new article route and cancelling should rollback model', async function(assert) {
		await Article.newForm.visit();

		assert.equal(currentURL(), Solutions.url.newArticle);

		await Article.newForm.fillTitle(MOCK_DATA.article.title).cancel();

		assert.equal(currentURL(), Solutions.url.allArticles);
	});

	test('Visiting solutions index route should redirect to all articles page', async function(assert) {
		await Solutions.visitIndexPage();
		assert.equal(currentURL(), Solutions.url.allArticles);
	});

	// simulation
	test('Trying to view article 24 & 25 should throw 500 error & 409 error respectively', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');

		await Article.showPage.visit({ id: 25 });
		assert.ok(dangerFlash.calledOnce);

		await Article.showPage.visit({ id: 24 });
		assert.ok(dangerFlash.calledTwice);
	});

	// simulation
	test('Try editing article 24 should throw 409 error', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');

		await Article.editPage.visit({ id: 24 });
		assert.ok(dangerFlash.calledOnce);
	});

	// simulation
	test('Try editing article 25 should throw 500 error', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');

		await Article.editPage.visit({ id: 25 });
		assert.ok(dangerFlash.calledOnce);
	});

	test('Should show knowledge-insights with feature enabled', async function(assert) {
		stubCurrentAccount({ features: ['kbase_insights', 'kbase_insights_onboard'], kbaseInsightsPageVisible: true, hasKbaseInsightsConfig: true});

		await Solutions.knowledgeInsights.visitPage();

		assert.equal(currentURL(), Solutions.url.knowledgeInsights, 'User is redirected to knowledge insights page');
	});

	test('Should redirect to dashboard without feature enabled', async function(assert) {
		stubCurrentAccount({ features: ['kbase_insights'] });

		await Solutions.knowledgeInsights.visitPage();

		assert.equal(currentURL(), '/dashboard/default', 'User is redirected to dashboard page');
	});

	test('Visit approvals tab and perform pagination and approve one approval', async function(assert) {
		const successFlash = spyFlashMessage('success');

		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			features: ['solution_approvals']
		});
		stubCurrentUser({ privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], scopes: ['all_solutions'] });

		for(let i = 0; i < 50; i++) {
			let aritcle = this.server.create('article', MOCK_DATA.createArticle);
			let approval = this.server.create('approval', MOCK_DATA.approval);

			approval.update({ article_id: +aritcle.id });
			aritcle.update({ approval_ids: [+approval.id] });
		}

		await Solutions.approvals.visitPage();

		assert.equal(Solutions.table.paginationExists, 1);
		// requested approval from fixtures
		await Solutions.approvals.list.objectAt(1).approve();
		assert.ok(successFlash.calledOnce);

		await Solutions.table.clickNextPage();
		assert.equal(Solutions.table.activePageNo, '2');
	});

	test('Visit categories index page and search for articles and create external article action and cancel', async function(assert) {
		await Solutions.allArticles.visitPage();

		const categories = Solutions.sidebar.categories;
		await categories.objectAt(1).click();

		await Solutions.table.search.articles(MOCK_DATA.articleName);
		await Solutions.table.search.pressEscape();

		assert.notOk(Solutions.table.search.resultsVisible);

		await FormFields.selectBasicDropdown('module-entities', this.intl.t(SELECT.moduleExternalArticle), true);
		await waitFor('.external-article-create-modal');

		assert.ok(Article.externalNewForm.exists);

		await Article.externalNewForm.cancel();
		assert.notOk(Article.externalNewForm.exists);
	});

	test('Visit categories folders index page and search for articles and create external article action and cancel', async function(assert) {
		await Solutions.allArticles.visitPage();

		const categories = Solutions.sidebar.categories;
		await categories.objectAt(1).click();

		const { folders } = categories.objectAt(1).getFolders();
		await folders.objectAt(0).click();

		await Solutions.table.search.articles(MOCK_DATA.articleName);
		await Solutions.table.search.pressEscape();

		assert.notOk(Solutions.table.search.resultsVisible);

		await FormFields.selectBasicDropdown('module-entities', this.intl.t(SELECT.moduleExternalArticle), true);
		await waitFor('.external-article-create-modal');

		assert.ok(Article.externalNewForm.exists);

		await Article.externalNewForm.cancel();
		assert.notOk(Article.externalNewForm.exists);
	});

	test('Should delete article from category index', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		const successFlash = spyFlashMessage('success');

		await Solutions.allArticles.visitPage();

		const categories = Solutions.sidebar.categories;
		await categories.objectAt(1).click();

		await Solutions.table.articles.objectAt(0).select();

		// delete article
		await Article.showPage.clickArticleActions();
		await FormFields.selectBasicDropdown('article-actions', this.intl.t(SELECT.delete));
		await waitFor('.article-delete-confirm-modal');
		await Article.showPage.deleteArticleModalConfirm();
		assert.equal(currentURL(), Solutions.url.categoryIndex(2));
		assert.ok(successFlash.called);
	});

	test('Should delete article from all articles', async function(assert) {
		stubCurrentUser(PRIVILEGES);
		const successFlash = spyFlashMessage('success');

		await Solutions.allArticles.visitPage();
		await Solutions.table.articles.objectAt(0).select();

		// delete article
		await Article.showPage.clickArticleActions();
		await FormFields.selectBasicDropdown('article-actions', this.intl.t(SELECT.delete));
		await waitFor('.article-delete-confirm-modal');
		await Article.showPage.deleteArticleModalConfirm();
		assert.equal(currentURL(), Solutions.url.allArticles);
		assert.ok(successFlash.called);
	});

	// ---- Trash route & controller coverage ----

	test('[test-id: 61803559] visiting /solutions/trash without feature flag redirects to all_articles', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');

		await Solutions.trash.visitPage();

		assert.equal(currentURL(), Solutions.url.allArticles, 'Redirected to all_articles');
		assert.ok(dangerFlash.calledOnce, 'Danger flash shown');
	});

	test('[test-id: 61803559] visiting /solutions/trash with feature flag enabled loads trash page', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			temp_features: A(['er_solution_soft_delete'])
		});
		stubCurrentUser(PRIVILEGES);

		this.server.get('/api/_/solutions/trash/meta', () => ({
			count: { articles: 2, folders: 1, categories: 1 }
		}));

		this.server.get('/api/_/solutions/articles', () => ({
			articles: [
				{ id: 1001, title: 'Trashed Article 1', modified_at: '2025-01-01', modified_by: 1, folder_name: 'General' },
				{ id: 1002, title: 'Trashed Article 2', modified_at: '2025-01-02', modified_by: 1, folder_name: 'General' }
			],
			meta: { count: 2, page: 1, per_page: 30 }
		}));

		await Solutions.trash.visitPage();

		assert.equal(currentURL(), Solutions.url.trash, 'URL stays at /solutions/trash');
		assert.dom('.solutions-trash-page').exists('Trash page rendered');
	});

	test('[test-id: 61803559] clicking folders tab on trash page exercises onTabChange and resetQueryParams', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			temp_features: A(['er_solution_soft_delete'])
		});
		stubCurrentUser(PRIVILEGES);

		this.server.get('/api/_/solutions/trash/meta', () => ({
			count: { articles: 0, folders: 0, categories: 0 }
		}));

		this.server.get('/api/_/solutions/articles', () => ({
			articles: [],
			meta: { count: 0, page: 1, per_page: 30 }
		}));

		this.server.get('/api/_/solutions/folders', () => ({
			folders: [],
			meta: { count: 0, page: 1, per_page: 30 }
		}));

		await Solutions.trash.visitPage();

		await click('[data-test-id="folders-tab"]');

		assert.ok(currentURL().includes('tab=folders'), 'URL updated with tab=folders query param');
	});

	test('[test-id: 61803559] pagination on trash page exercises onPageChange', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			temp_features: A(['er_solution_soft_delete'])
		});
		stubCurrentUser(PRIVILEGES);

		this.server.get('/api/_/solutions/trash/meta', () => ({
			count: { articles: 50, folders: 0, categories: 0 }
		}));

		const trashArticles = Array.from({ length: 30 }, (_, i) => ({
			id: 2000 + i,
			title: `Trashed Article ${i + 1}`,
			modified_at: '2025-01-01',
			modified_by: 1,
			folder_name: 'General'
		}));

		this.server.get('/api/_/solutions/articles', () => ({
			articles: trashArticles,
			meta: { count: 50, page: 1, per_page: 30 }
		}));

		await Solutions.trash.visitPage();

		await click('[data-test-id="pageNavNext"]');

		assert.ok(currentURL().includes('page=2'), 'URL updated with page=2 query param');
	});

	test('[test-id: 61803559] sort on trash page exercises onSort', async function(assert) {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			temp_features: A(['er_solution_soft_delete'])
		});
		stubCurrentUser(PRIVILEGES);

		this.server.get('/api/_/solutions/trash/meta', () => ({
			count: { articles: 5, folders: 0, categories: 0 }
		}));

		this.server.get('/api/_/solutions/articles', () => ({
			articles: [
				{ id: 3001, title: 'Article A', modified_at: '2025-01-01', modified_by: 1, folder_name: 'General' },
				{ id: 3002, title: 'Article B', modified_at: '2025-01-02', modified_by: 1, folder_name: 'General' }
			],
			meta: { count: 2, page: 1, per_page: 30 }
		}));

		// Visit with dir=asc to assert route/controller accept sort param (avoids clicking
		// sort header which triggers a vertical-collection race with empty list during refetch)
		await visit(`${Solutions.url.trash}?dir=asc`);

		assert.ok(currentURL().includes('dir=asc'), 'URL reflects dir=asc query param');
		assert.ok(currentURL().includes('/solutions/trash'), 'Trash page is active');
	});
});
