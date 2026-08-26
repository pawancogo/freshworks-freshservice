import { set, setProperties } from '@ember/object';
import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitFor, click, find, settled } from '@ember/test-helpers';
import sinon from 'sinon';
import { t } from 'ember-intl/test-support';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import Article from 'freshservice/tests/pages/components/module-solutions/article';
import Solutions from 'freshservice/tests/pages/components/module-solutions/common';
import EmptyState from 'freshservice/tests/pages/components/ui-components/common-module/empty-states';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';
import { APPLICABILITY_QUERY_PARAMS, APPLICABILITY_FILTER_ENUM, APPLICABILITY_FILTER_OPTIONS } from 'freshservice/msp/constants/solutions/article';
import { ARTICLE_STATUS_IDS } from 'freshservice/constants/solutions/article';

const SELECT = {
	user: 'Test',
	folder: 'Move Folder & Folder with visibility Departments'
};

const PRIVILEGES = {
	scoped_privileges: { 0: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution'], 1: [], 2: [], 3: [] },
	privileges: ['view_solutions', 'manage_solutions', 'publish_solution', 'delete_solution']
};

const ACCOUNT_WITH_ARTICLE_LIFECYCLE = {
	isSingleWsMode: true,
	isMultiWorkspaceMode: false,
	accountData: {
		freddy_configs: {
			kbase_insights_toggle_eligible: true,
			kbase_insights_config: true
		}
	},
	temp_features: ['mee_article_lifecycle']
};

module('Integration | Component | module-solutions/article-table', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false,
			accountData: {
				freddy_configs: {
					kbase_insights_toggle_eligible: true,
					kbase_insights_config: true
				}
			}
		});
		stubCurrentUser(PRIVILEGES);
		this.owner.lookup('router:main').setupRouter(); // eslint-disable-line

		this.server.loadFixtures('categories');
		this.server.loadFixtures('folders');
		this.server.loadFixtures('articles');

		set(this, 'store', this.owner.lookup('service:store'));
	});

	test('Should select 10 articles and perform cancel action on each bulk action', async function(assert) {
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 10);

		await Solutions.table.bulkActions.clickChangeAuthor();
		await waitFor('.solution-change-author-modal');
		await Solutions.table.bulkActions.modalCancel();
		assert.notOk(Solutions.table.bulkActions.changeAuthorModal);

		await Solutions.table.bulkActions.clickChangeStatus();
		await waitFor('.solution-change-status-modal');
		await Solutions.table.bulkActions.modalCancel();
		assert.notOk(Solutions.table.bulkActions.changeStatusModal);

		await Solutions.table.bulkActions.clickChangeFolder();
		await waitFor('.solution-change-folder-modal');
		await Solutions.table.bulkActions.modalCancel();
		assert.notOk(Solutions.table.bulkActions.changeFolderModal);

		await Solutions.table.bulkActions.clickBulkDelete();
		await waitFor('.solution-delete-confirm-modal');
		await Solutions.table.bulkActions.modalCancel();
		assert.notOk(Solutions.table.bulkActions.deleteArticlesModal);
	});

	test('Should click toggle checkbox for single/all action and bulk actions must be shown respectively', async function(assert) {
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectAll();
		assert.ok(Solutions.table.bulkActions.exists);
		assert.equal(Solutions.table.bulkActions.count, 4);
	});

	test('Should perform change author bulk action on one article (success)', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.articles.objectAt(0).checkBox();
		await Solutions.table.bulkActions.clickChangeAuthor();
		await waitFor('.solution-change-author-modal');
		await FormFields.autocompleteSelectMultiple('userId', SELECT.user, '0');
		await Solutions.table.bulkActions.confirmChangeAuthor();

		assert.ok(successFlash.calledOnce);
	});

	test('Should perform change status bulk action on one article (success)', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.articles.objectAt(0).checkBox();
		await Solutions.table.bulkActions.clickChangeStatus();
		await waitFor('.solution-change-status-modal');
		await Solutions.table.bulkActions.selectDraftStatus();
		await Solutions.table.bulkActions.confirmChangeStatus();

		assert.ok(successFlash.calledOnce);
	});

	test('Should perform change folder bulk action on one article (success)', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.articles.objectAt(0).checkBox();
		await Solutions.table.bulkActions.clickChangeFolder();
		await waitFor('.solution-change-folder-modal');
		await FormFields.autocompleteSelectMultiple('folderId', SELECT.folder, '0');
		await Solutions.table.bulkActions.confirmChangeFolder();

		assert.ok(successFlash.calledOnce);
	});

	test('Should perform delete bulk action on one article (success)', async function(assert) {
		const successFlash = spyFlashMessage('success');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.articles.objectAt(0).checkBox();
		await Solutions.table.bulkActions.clickBulkDelete();
		await waitFor('.solution-delete-confirm-modal');
		await Solutions.table.bulkActions.confirmBulkDelete();

		assert.ok(successFlash.calledOnce);
	});

	test('Should perform bulk change author on 10 articles (failure)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 10);
		await Solutions.table.bulkActions.clickChangeAuthor();
		await waitFor('.solution-change-author-modal');
		await FormFields.autocompleteSelectMultiple('userId', SELECT.user, '0');
		await Solutions.table.bulkActions.confirmChangeAuthor();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk change author on 15 articles (partial failure)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 15);
		await Solutions.table.bulkActions.clickChangeAuthor();
		await waitFor('.solution-change-author-modal');
		await FormFields.autocompleteSelectMultiple('userId', SELECT.user, '0');
		await Solutions.table.bulkActions.confirmChangeAuthor();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk change author on 5 articles (permission failure)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 5);
		await Solutions.table.bulkActions.clickChangeAuthor();
		await waitFor('.solution-change-author-modal');
		await FormFields.autocompleteSelectMultiple('userId', SELECT.user, '0');
		await Solutions.table.bulkActions.confirmChangeAuthor();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk change status on 10 articles (failure)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 10);
		await Solutions.table.bulkActions.clickChangeStatus();
		await waitFor('.solution-change-status-modal');
		await Solutions.table.bulkActions.selectDraftStatus();
		await Solutions.table.bulkActions.confirmChangeStatus();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk change status on 15 articles (partial failure)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 15);
		await Solutions.table.bulkActions.clickChangeStatus();
		await waitFor('.solution-change-status-modal');
		await Solutions.table.bulkActions.selectDraftStatus();
		await Solutions.table.bulkActions.confirmChangeStatus();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk change folder on 10 articles (failure)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 10);
		await Solutions.table.bulkActions.clickChangeFolder();
		await waitFor('.solution-change-folder-modal');
		await FormFields.autocompleteSelectMultiple('folderId', SELECT.folder, '0');
		await Solutions.table.bulkActions.confirmChangeFolder();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk change folder on 15 articles (partial failure)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 15);
		await Solutions.table.bulkActions.clickChangeFolder();
		await waitFor('.solution-change-folder-modal');
		await FormFields.autocompleteSelectMultiple('folderId', SELECT.folder, '0');
		await Solutions.table.bulkActions.confirmChangeFolder();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk delete on 10 articles (failure)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 10);
		await Solutions.table.bulkActions.clickBulkDelete();
		await waitFor('.solution-delete-confirm-modal');
		await Solutions.table.bulkActions.confirmBulkDelete();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk delete on 15 articles (partial failure)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectArticles(Solutions.table.articles, 15);
		await Solutions.table.bulkActions.clickBulkDelete();
		await waitFor('.solution-delete-confirm-modal');
		await Solutions.table.bulkActions.confirmBulkDelete();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk change author on all articles (partial success)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectAll();
		await Solutions.table.bulkActions.clickChangeAuthor();
		await waitFor('.solution-change-author-modal');
		await FormFields.autocompleteSelectMultiple('userId', SELECT.user, '0');
		await Solutions.table.bulkActions.confirmChangeAuthor();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk change status on all articles (partial success)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectAll();
		await Solutions.table.bulkActions.clickChangeStatus();
		await waitFor('.solution-change-status-modal');
		await Solutions.table.bulkActions.selectDraftStatus();
		await Solutions.table.bulkActions.confirmChangeStatus();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk change folder on all articles (partial success)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.selectAll();
		await Solutions.table.bulkActions.clickChangeFolder();
		await waitFor('.solution-change-folder-modal');
		await FormFields.autocompleteSelectMultiple('folderId', SELECT.folder, '0');
		await Solutions.table.bulkActions.confirmChangeFolder();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should perform bulk delete on all articles (partial success)', async function(assert) {
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
		await Solutions.table.selectAll();
		await Solutions.table.bulkActions.clickBulkDelete();
		await waitFor('.solution-delete-confirm-modal');
		await Solutions.table.bulkActions.confirmBulkDelete();

		assert.ok(dangerFlash.calledOnce);
	});

	test('Should load external article and click edit and cancel should load show page', async function(assert){
		stubCurrentUser(PRIVILEGES);
		const articles = await this.store.query('article', { page: 1, category_id: 4 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.clickFirstExternalArticle();
		assert.ok(Article.externalShowPage.exists);

		await Article.externalShowPage.clickEdit();
		assert.ok(Article.externalEditForm.exists);

		await Article.externalEditForm.cancel();
		assert.ok(Article.externalShowPage.exists);
	});

	test('Should render empty state for no articles', async function(assert){
		const articles = await this.store.query('article', { page: 1, category_id: 3 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		assert.ok(Solutions.table.emptyStateVisible);
	});

	test('Should not show select all if no permission', async function(assert){
		stubCurrentUser();

		const articles = await this.store.query('article', { page: 1, category_id: 1 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		assert.equal(Solutions.table.selectArticleCount.length, 0);
	});

	test('Should throw error when deleting external article from table', async function(assert){
		stubCurrentUser(PRIVILEGES);
		const dangerFlash = spyFlashMessage('danger');
		const articles = await this.store.query('article', { page: 1, category_id: 4 });
		set(this, 'model', { articles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);

		await Solutions.table.articles.objectAt(1).selectExternal();
		await Article.externalShowPage.clickDelete();
		assert.ok(Article.externalShowPage.confirmDeleteModal.exists);
		await Article.externalShowPage.confirmDeleteModal.submit();
		assert.ok(dangerFlash.calledOnce);
	});

	test('Should render empty state when conditions are met', async function(assert){
		/**
			* Conditions for loading Empty State
			* User belongs to NA region
			* User has manage access for the module
			* No data is present for the module
			* Trial account
			* Single Workspace mode
			*/

		// To set current route as 'all_articles'
		this.router = this.owner.lookup("router:main"); // eslint-disable-line
		this.router.currentRoute = {
			params: {
				filter_type: 'all_articles'
			},
			queryParams: {}
		}
		this.router.currentRouteName = 'solutions.index.all_articles';
		this.router.setupRouter();

		stubCurrentAccount({
			isSingleWsMode: true,
			NARegionSignup: true,
			subscription: {
				account_in_trail: true
			},
			accountData: {
				freddy_configs: {
					kbase_insights_toggle_eligible: true,
					kbase_insights_config: true
				}
			}

		});
		const refreshStub = sinon.stub(this.owner.lookup('route:solutions.index.all_articles'), 'refresh');
		const refreshMainStub = sinon.stub(this.owner.lookup('route:solutions'), 'refresh');
			const mockResponseLoadSampleDataSuccess = {
				failed_modules: [],
				success_modules: ['solution_articles']
			}
			this.server.post('/api/_/load-sample-data', () => mockResponseLoadSampleDataSuccess);

		const noArticles = await this.store.query('article', { page: 1, category_id: 3 });
		set(this, 'model', { articles: noArticles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
		assert.ok(EmptyState.emptyStateVisible);
		assert.ok(EmptyState.emptyStateIllustrationVisible);
		assert.equal(EmptyState.emptyStateHeaderText, this.intl.t('fs.solutions.empty_state.title'));
		assert.equal(EmptyState.emptyStateDescText, this.intl.t('fs.solutions.empty_state.desc'));
		await EmptyState.clickLoadSampleData();
		assert.true(refreshStub.calledOnce);
		assert.true(refreshMainStub.calledOnce);
	});

	test('Should render translated article in empty state when conditions are met', async function(assert){
		this.router = this.owner.lookup("router:main"); // eslint-disable-line
		this.router.currentRoute = {
			params: {
				filter_type: 'all_articles'
			},
			queryParams: {}
		}
		this.router.currentRouteName = 'solutions.index.all_articles';

		this.router.setupRouter();
		this.solutions = this.owner.lookup('service:solutions');
		set(this.solutions, 'agentHasPermission', true);

		stubCurrentAccount({
			isSingleWsMode: true,
			NARegionSignup: true,
			subscription: {
				account_in_trail: true
			},
			accountData: {
				freddy_configs: {
					kbase_insights_toggle_eligible: true,
					kbase_insights_config: true
				}
			}
		});
		stubCurrentUser({
			privileges: ['publish_solution']
		});
		setProperties(this, {
			'solutions.supportedLang': ['fr', 'es'],
			'solutions.currentLang': 'en',
			'solutions.defaultLang': 'fr',
		});
		const mockResponseLoadSampleDataSuccess = {
			failed_modules: [],
			success_modules: ['solution_articles']
		}
		this.server.post('/api/_/load-sample-data', () => mockResponseLoadSampleDataSuccess);

		const noArticles = await this.store.query('article', { page: 1, category_id: 3 });
		set(this, 'model', { articles: noArticles });
		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
		assert.ok(Article.translateArticle.exists, 'Translated article is rendered');
	});

	test('Should refresh current and parent routes after loading sample data', async function(assert) {
		this.router = this.owner.lookup("router:main"); // eslint-disable-line
		this.router.currentRoute = { params: { filter_type: 'all_articles' }, queryParams: {} };
		this.router.currentRouteName = 'solutions.index.all_articles';
		this.router.setupRouter();

		const solutions = this.owner.lookup('service:solutions');
		set(solutions, 'showEmptyStateOnLoad', true);

		const refreshStub = sinon.stub(this.owner.lookup('route:solutions.index.all_articles'), 'refresh');
		const refreshMainStub = sinon.stub(this.owner.lookup('route:solutions'), 'refresh');
		this.server.post('/api/_/load-sample-data', () => ({
			failed_modules: [],
			success_modules: ['solution_articles']
		}));

		const noArticles = await this.store.query('article', { page: 1, category_id: 3 });
		set(this, 'model', { articles: noArticles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
		assert.ok(EmptyState.emptyStateVisible);
		await EmptyState.clickLoadSampleData();
		assert.ok(refreshStub.calledOnce);
		assert.ok(refreshMainStub.calledOnce);
	});

	test('Should show article templates modal on create article click when templates are available', async function(assert) {
		const currentAccount = this.owner.lookup('service:current-account');
		set(currentAccount, 'temp_features', ['mee_article_templates']);

		const solutions = this.owner.lookup('service:solutions');
		set(solutions, 'hasArticleTemplates', true);

		const noArticles = await this.store.query('article', { page: 1, category_id: 3 });
		set(this, 'model', { articles: noArticles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
		await click('[data-test-id="create-article-from-table"]');

		assert.ok(find('[data-test-id="react-content-wrapper"]'), 'Article templates modal should be rendered');
	});

	test('Should navigate to new article on create article click when templates are not available', async function(assert) {
		const router = this.owner.lookup('service:router');
		sinon.stub(router, 'transitionTo');

		const noArticles = await this.store.query('article', { page: 1, category_id: 3 });
		set(this, 'model', { articles: noArticles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
		await click('[data-test-id="create-article-from-table"]');

		assert.true(router.transitionTo.calledWith('solutions.articles.new'));
	});

	test('Should render emptySatePage when no articles are present in all_articles route and mee_article_lifecycle is enabled', async function(assert) {
		this.router = this.owner.lookup("router:main"); // eslint-disable-line
		this.router.currentRoute = {
			params: {
				filter_type: 'all_articles'
			},
			queryParams: {}
		}
		this.router.currentRouteName = 'solutions.index.all_articles';
		this.router.setupRouter();

		stubCurrentAccount({
			temp_features: ['mee_article_lifecycle'],
			isSingleWsMode: true,
			NARegionSignup: true,
			subscription: {
				account_in_trail: true
			}
		});

		const noArticles = await this.store.query('article', { page: 1, category_id: 3 });
		set(this, 'model', { articles: noArticles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
		assert.ok(EmptyState.emptyStateVisible);
	});

	test('Should close article templates modal when React component sends a close signal', async function(assert) {
		const currentAccount = this.owner.lookup('service:current-account');
		set(currentAccount, 'temp_features', ['mee_article_templates']);

		const solutions = this.owner.lookup('service:solutions');
		set(solutions, 'hasArticleTemplates', true);

		sinon.stub(this.owner.lookup('service:router'), 'transitionTo');

		const noArticles = await this.store.query('article', { page: 1, category_id: 3 });
		set(this, 'model', { articles: noArticles });

		await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
		await click('[data-test-id="create-article-from-table"]');
		assert.ok(find('[data-test-id="react-content-wrapper"]'), 'Modal should be open');

		// Simulate the React component signalling a template selection via window MessageChannel.
		// RenderReactComponent sets up port2 as its messagePort on receiving the 'init' event;
		// messages sent on port1 then arrive at port2.onmessage → messageCallback → toggleModal().
		const { port1, port2 } = new MessageChannel();
		window.postMessage(
			{ type: 'fs-react-mfe-host-main-init', domElementSelectorId: '#new-article-templates-modal' },
			'*',
			[port2]
		);
		await new Promise(resolve => setTimeout(resolve, 0));
		port1.postMessage({
			action: 'dataShared',
			payload: { type: 'solutions', templateData: { title: 'T', content: 'C', id: '1' } }
		});
		await settled();

		assert.notOk(find('[data-test-id="react-content-wrapper"]'), 'Modal should be closed after toggle');
	});

	module('isStatusFilterApplied sort behaviour', function(nestedHooks) {
		nestedHooks.beforeEach(function() {
			// eslint-disable-next-line ember/no-private-routing-service
			const router = this.owner.lookup('router:main');
			router.currentRoute = { params: { filter_type: 'all_articles' }, queryParams: {} };
		});

		test('Should disable sort toggles for non-status columns when status filter is applied', async function(assert) {
			const articles = await this.store.query('article', { page: 1 });
			set(this, 'model', { articles });

			await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" @isStatusFilterApplied={{true}} />`);

			assert.equal(Solutions.table.sortToggleCount, 1, 'Only the status column has a sort toggle when status filter is applied');
		});

		test('Should restore all column sort toggles after status filter is removed', async function(assert) {
			const articles = await this.store.query('article', { page: 1 });
			set(this, 'model', { articles });
			set(this, 'isStatusFilterApplied', true);

			await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" @isStatusFilterApplied={{this.isStatusFilterApplied}} />`);
			assert.equal(Solutions.table.sortToggleCount, 1, 'Only status column sortable with filter applied');

			set(this, 'isStatusFilterApplied', false);
			await settled();

			assert.ok(Solutions.table.sortToggleCount > 1, 'Multiple columns sortable after status filter is removed');
		});
	});

	module('Integration | Component | module-solutions/article-table/table-cells/article-status', function (nestedHooks) {
		nestedHooks.beforeEach(async function () {
			this.articleRow = await this.store.findRecord('article', 1);
			this.statusValue = ARTICLE_STATUS_IDS.PUBLISHED;
		});

		test('Should render In review, Edits suggested, and Approved in article list status cell | TC-61823932 | TC-61823933 | TC-61823934', async function (assert) {
			const cases = [
				{ value: ARTICLE_STATUS_IDS.IN_REVIEW, labelKey: 'fs.common.in_review' },
				{ value: ARTICLE_STATUS_IDS.EDITS_SUGGESTED, labelKey: 'fs.common.edits_suggested' },
				{ value: ARTICLE_STATUS_IDS.APPROVED, labelKey: 'fs.common.approved' }
			];

			assert.expect(cases.length);

			for (const { value, labelKey } of cases) {
				this.statusValue = value;

				await render(hbs`<ModuleSolutions::ArticleTable::TableCells::ArticleStatus @value={{this.statusValue}} @row={{this.articleRow}} />`);

				const badge = find('.ember-badge');
				assert.equal(
					badge.textContent.trim(),
					t(labelKey),
					`list status cell should show ${labelKey} for value ${value}`
				);
			}
		});

		test('should render review-expired indicator when article is expired and mee_article_lifecycle is enabled | TC-61823973', async function (assert) {
			stubCurrentAccount(ACCOUNT_WITH_ARTICLE_LIFECYCLE);

			this.articleRow.set('expired', true);

			await render(hbs`<ModuleSolutions::ArticleTable::TableCells::ArticleStatus @value={{this.statusValue}} @row={{this.articleRow}} />`);

			assert.ok(
				Article.table.articleStatus.reviewExpiredIconExists,
				'should render review-expired indicator when article is expired and mee_article_lifecycle is enabled'
			);
		});

		test('should not render review-expired icon when article is within review date or has no review-date expiry | TC-61823975 | TC-61823976', async function (assert) {
			stubCurrentAccount(ACCOUNT_WITH_ARTICLE_LIFECYCLE);

			this.articleRow.set('expired', false);

			await render(hbs`<ModuleSolutions::ArticleTable::TableCells::ArticleStatus @value={{this.statusValue}} @row={{this.articleRow}} />`);

			assert.notOk(
				Article.table.articleStatus.reviewExpiredIconExists,
				'Should not render review-expired icon when article is within review date or has no review-date expiry'
			);
		});

		test('should remove review-expired icon from the cell when article is no longer past review date | TC-61823978 | TC-61823979', async function (assert) {
			stubCurrentAccount(ACCOUNT_WITH_ARTICLE_LIFECYCLE);

			this.articleRow.set('expired', true);
			await render(hbs`<ModuleSolutions::ArticleTable::TableCells::ArticleStatus @value={{this.statusValue}} @row={{this.articleRow}} />`);

			assert.ok(Article.table.articleStatus.reviewExpiredIconExists, 'icon shown when expired');

			this.articleRow.set('expired', false);
			await settled();

			assert.notOk(
				Article.table.articleStatus.reviewExpiredIconExists,
				'Should remove icon after renewal / clearing past-review state'
			);
		});

		test('should render tooltip when hovering over review-expired indicator', async function (assert) {
			stubCurrentAccount(ACCOUNT_WITH_ARTICLE_LIFECYCLE);

			this.articleRow.set('expired', true);

			await render(hbs`<ModuleSolutions::ArticleTable::TableCells::ArticleStatus @value={{this.statusValue}} @row={{this.articleRow}} />`);

			await Article.table.articleStatus.reviewExpiredIconHover();

			assert.ok(
				Article.table.articleStatus.reviewExpiredTooltipExists,
				'should render tooltip when hovering over review-expired indicator'
			);
		});
	});

	module('Applicable-to filter in MSP account', function(hooks) {
		hooks.beforeEach(function() {
			stubCurrentAccount({
				isSingleWsMode: false,
				isMultiWorkspaceMode: true,
				msp: true,
				accountData: {
				freddy_configs: {
					kbase_insights_toggle_eligible: true,
					kbase_insights_config: true
				}
			}
			});
			this.server.loadFixtures('workspaces');
			this.sinon = getSinonContext();
			// eslint-disable-next-line ember/no-private-routing-service
			const router = this.owner.lookup("router:main");
			router.currentRoute = {
				params: {
					filter_type: 'all_articles'
				},
				queryParams: {}
			}
			router.currentRouteName = 'solutions.index.all_articles';

			router.setupRouter();
		});

		test('MSP_ENV: should render applicable-to filter in Article table', async function(assert) {
			const articles = await this.store.query('article', { page: 1 });
			set(this, 'model', { articles });
			assert.expect(APPLICABILITY_FILTER_OPTIONS.length + 2);
			await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
			assert.equal(Article.applicableToFilter.dropdownTrigger.text, t('fs.solutions.article.applicable_to.all'), 'Applicable-to filter is rendered');
			await Article.applicableToFilter.dropdownTrigger.click();
			assert.equal(Article.applicableToFilter.filterMenu.options.length, 3, 'Applicable-to filter dropdown items are rendered');
			Article.applicableToFilter.filterMenu.options.forEach((option, index) => {
				assert.equal(option.text, t(APPLICABILITY_FILTER_OPTIONS[index].label), 'Applicable-to filter dropdown items are rendered');
			});
		});

		test('MSP_ENV: should load with correct filter based on the url queryParam: included_workspaces', async function(assert) {
			// eslint-disable-next-line ember/no-private-routing-service
			const router = this.owner.lookup("router:main");
			const workspace = await this.store.findRecord('workspace', 8);
			router.currentRoute = {
				params: {
					filter_type: 'all_articles'
				},
				queryParams: {
					[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.APPLICABLE]]: workspace.id
				}
			}
			router.currentRouteName = 'solutions.index.all_articles';
			router.setupRouter();
			const articles = await this.store.query('article', { page: 1 });
			set(this, 'model', { articles });
			await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
			assert.equal(Article.applicableToFilter.dropdownTrigger.text, `${t('fs.solutions.article.applicable_to.applicable')} ${workspace.name}`, 'Selected filter is rendered');
		});

		test('MSP_ENV: should load with correct filter based on the url queryParam: excluded_workspaces', async function(assert) {
			// eslint-disable-next-line ember/no-private-routing-service
			const router = this.owner.lookup("router:main");
			const workspace = await this.store.findRecord('workspace', 8);
			router.currentRoute = {
				params: {
					filter_type: 'all_articles'
				},
				queryParams: {
					[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE]]: workspace.id
				}
			}
			router.currentRouteName = 'solutions.index.all_articles';
			router.setupRouter();
			const articles = await this.store.query('article', { page: 1 });
			set(this, 'model', { articles });
			await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
			assert.equal(Article.applicableToFilter.dropdownTrigger.text, `${t('fs.solutions.article.applicable_to.not_applicable')} ${workspace.name}`, 'Selected filter is rendered');
		});

		test('MSP_ENV: should render "articles applicable to" client filter', async function(assert) {
			const articles = await this.store.query('article', { page: 1 });
			set(this, 'model', { articles });
			this.router =  this.owner.lookup("service:router");
			this.sinon.stub(this.router, 'transitionTo');
			await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
			await Article.applicableToFilter.dropdownTrigger.click();
			await Article.applicableToFilter.filterMenu.options[1].click(); // applicable-to filter
			await Article.applicableToFilter.filterMenu.applicableToAutoComplete.trigger.input.fillIn('Test');
			assert.ok(Article.applicableToFilter.filterMenu.applicableToAutoComplete.dropdown.options.length, 'Renders applicable-to filter client search options');
			const selectedOptionIndex = 0;
			await Article.applicableToFilter.filterMenu.applicableToAutoComplete.dropdown.options[selectedOptionIndex].click();
			assert.ok(this.router.transitionTo.calledWithExactly(
				'solutions.index.all_articles',
				'all_articles',
				{
					queryParams: {
						included_workspaces: workspaceListData.workspaces[selectedOptionIndex].id,
						excluded_workspaces: null
					}
				}
			), 'Loaded articles applicable to selected client');
		});

		test('MSP_ENV: should render "articles not applicable to" client filter', async function(assert) {
			const articles = await this.store.query('article', { page: 1 });
			set(this, 'model', { articles });
			this.router =  this.owner.lookup("service:router");
			this.sinon.stub(this.router, 'transitionTo');
			await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
			await Article.applicableToFilter.dropdownTrigger.click();
			await Article.applicableToFilter.filterMenu.options[2].click(); // not applicable to filter
			await Article.applicableToFilter.filterMenu.notApplicableToAutoComplete.trigger.input.fillIn('Test');
			assert.ok(Article.applicableToFilter.filterMenu.notApplicableToAutoComplete.dropdown.options.length, 'Renders applicable-to filter client search options');
			const selectedOptionIndex = 0;
			await Article.applicableToFilter.filterMenu.notApplicableToAutoComplete.dropdown.options[selectedOptionIndex].click();
			assert.ok(this.router.transitionTo.calledWithExactly(
				'solutions.index.all_articles',
				'all_articles',
				{
					queryParams: {
						included_workspaces: null,
						excluded_workspaces: workspaceListData.workspaces[selectedOptionIndex].id
					}
				}
			), 'Loaded articles not applicable to selected client');
		});

		test('MSP_ENV: should render "all articles"' , async function(assert) {
			const articles = await this.store.query('article', { page: 1 });
			set(this, 'model', { articles });
			this.router =  this.owner.lookup("service:router");
			this.sinon.stub(this.router, 'transitionTo');
			await render(hbs`<ModuleSolutions::ArticleTable @model={{model}} @type="article" />`);
			await Article.applicableToFilter.dropdownTrigger.click();
			await Article.applicableToFilter.filterMenu.options[0].click(); // all articles
			assert.ok(this.router.transitionTo.calledWithExactly(
				'solutions.index.all_articles',
				'all_articles',
				{
					queryParams: {
						included_workspaces: null,
						excluded_workspaces: null
					}
				}
			), 'Loaded all articles');
		});

		test('MSP_ENV: should able to render with correct filter based on the url with included_workspaces param', async function(assert) {
			// eslint-disable-next-line ember/no-private-routing-service
			const router = this.owner.lookup("router:main");
			const workspace = await this.store.findRecord('workspace', 8);
			router.currentRoute = {
				params: {
					filter_type: 'all_articles'
				},
				queryParams: {
					[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.APPLICABLE]]: workspace.id
				}
			}
			router.currentRouteName = 'solutions.index.all_articles';

			router.setupRouter();

			const articles = await this.store.query('article', { page: 1 });
			this.allFilter = APPLICABILITY_FILTER_ENUM.ALL;
			this.onApplicableToFilterChangeSpy = this.sinon.spy();
			set(this, 'model', { articles });
			await render(hbs`<ModuleSolutions::ArticleTable::ApplicableToFilter
				@model = {{this.model}}
				@selectedFilter={{this.allFilter}}
				@onApplicableToFilterChange={{this.onApplicableToFilterChangeSpy}}
			/>`);
			assert.ok(this.onApplicableToFilterChangeSpy.calledWithExactly(APPLICABILITY_FILTER_ENUM.APPLICABLE, workspace), 'Sets the selected filter based on the url');
		});

		test('MSP_ENV: should able to render with correct filter based on the url with excluded_workspaces param', async function(assert) {
			// eslint-disable-next-line ember/no-private-routing-service
			const router = this.owner.lookup("router:main");
			const workspace = await this.store.findRecord('workspace', 8);
			router.currentRoute = {
				params: {
					filter_type: 'all_articles'
				},
				queryParams: {
					[APPLICABILITY_QUERY_PARAMS[APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE]]: workspace.id
				}
			}
			router.currentRouteName = 'solutions.index.all_articles';

			router.setupRouter();

			const articles = await this.store.query('article', { page: 1 });
			this.allFilter = APPLICABILITY_FILTER_ENUM.ALL;
			this.onApplicableToFilterChangeSpy = this.sinon.spy();
			set(this, 'model', { articles });
			await render(hbs`<ModuleSolutions::ArticleTable::ApplicableToFilter
				@model = {{this.model}}
				@selectedFilter={{this.allFilter}}
				@onApplicableToFilterChange={{this.onApplicableToFilterChangeSpy}}
			/>`);
			assert.ok(this.onApplicableToFilterChangeSpy.calledWithExactly(APPLICABILITY_FILTER_ENUM.NOT_APPLICABLE, workspace), 'Sets the selected filter based on the url');
		});
	});
});
