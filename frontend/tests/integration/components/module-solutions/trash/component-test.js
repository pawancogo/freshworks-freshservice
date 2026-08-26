import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render, click, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { Response } from 'miragejs';
import Service from '@ember/service';

const TEST_USER = {
	privileges: ['manage_solutions', 'delete_solution']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	trashPage: '.solutions-trash-page',
	trashHeader: '.trash-header h3',
	tabPane: '.tabs__content__pane',
	tabList: '.tabs__items',
	tabItem: '.tabs__items .tabs__item',
	articlesTab: '[data-test-id="articles-tab"]',
	foldersTab: '[data-test-id="folders-tab"]',
	categoriesTab: '[data-test-id="categories-tab"]',
	badgeCount: '.badge-count',
	banner: '.solutions-trash-info',
	actionsColumnHeader: '.cell-article-header-actions',
	checkboxColumnHeader: '.cell-article-header-check-box'
};

module('Integration | Component | module-solutions/trash/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();
		this.intl = this.owner.lookup('service:intl');

		// Stub agents-groups service to prevent async fetch in constructor
		class AgentsGroupsStub extends Service {
			isRunning = false;

			getAgent(id) {
				const agents = { 1: { name: 'Test Agent' } };
				return agents[id] || null;
			}
		}

		this.owner.unregister('service:agents-groups');
		this.owner.register('service:agents-groups', AgentsGroupsStub);

		set(this, 'tabOrder', ['articles', 'folders', 'categories']);
		set(this, 'tab', 'articles');
		set(this, 'page', 1);
		set(this, 'sortBy', 'updated_at');
		set(this, 'dir', 'desc');
		set(this, 'onTabChange', this.sinon.stub());
		set(this, 'onPageChange', this.sinon.stub());
		set(this, 'onSort', this.sinon.stub());

		// Default meta response
		this.server.get('/api/_/solutions/trash/meta', () => ({
			count: { articles: 5, folders: 3, categories: 2 }
		}));

		// Stub the content fetch to prevent child component errors
		this.server.get('/api/_/solutions/articles', () => ({
			articles: [],
			meta: { count: 0, page: 1, per_page: 30 }
		}));
		this.server.get('/api/_/solutions/folders', () => ({
			folders: [],
			meta: { count: 0, page: 1, per_page: 30 }
		}));
		this.server.get('/api/_/solutions/categories', () => ({
			categories: [],
			meta: { count: 0, page: 1, per_page: 30 }
		}));
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::Trash
				@tab={{this.tab}}
				@tabOrder={{this.tabOrder}}
				@onTabChange={{this.onTabChange}}
				@page={{this.page}}
				@sortBy={{this.sortBy}}
				@dir={{this.dir}}
				@onPageChange={{this.onPageChange}}
				@onSort={{this.onSort}}
			/>
		`);
	}

	test('[test-id: 61803559] Renders trash page with header and banner', async function (assert) {
		await renderComponent.call(this);

		assert.dom(SELECTORS.trashPage).exists('Trash page container is rendered');
		assert.dom(SELECTORS.trashHeader).exists('Trash title header is present');
		assert.dom(SELECTORS.banner).exists('Info banner is present');
	});

	test('[test-id: 61803559] Renders tabs with correct labels', async function (assert) {
		await renderComponent.call(this);

		assert.dom(SELECTORS.articlesTab).exists('Articles tab is rendered');
		assert.dom(SELECTORS.foldersTab).exists('Folders tab is rendered');
		assert.dom(SELECTORS.categoriesTab).exists('Categories tab is rendered');
	});

	test('[test-id: 61803559] Shows badge counts from meta API', async function (assert) {
		await renderComponent.call(this);

		const badges = this.element.querySelectorAll(SELECTORS.badgeCount);
		assert.ok(badges.length >= 1, 'Badge counts are rendered');

		// Articles badge should show 5
		const articlesTabBadge = badges[0];
		assert.strictEqual(articlesTabBadge.textContent.trim(), '5', 'Articles badge shows 5');
	});

	test('[test-id: 61803559] Defaults to correct active tab from @tab arg', async function (assert) {
		await renderComponent.call(this);

		assert.dom(`${SELECTORS.tabPane}#articles`).exists('Articles tab pane is present');
	});

	test('[test-id: 61803559] Tab change triggers onTabChange callback', async function (assert) {
		await renderComponent.call(this);

		await click(SELECTORS.foldersTab);
		assert.ok(this.onTabChange.called, 'onTabChange was called when tab clicked');
	});

	test('Handles meta API failure with flash error', async function (assert) {
		this.server.get('/api/_/solutions/trash/meta', () => new Response(500, {}, { error: 'Server error' }));

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent.call(this);

		assert.ok(dangerFlash.calledOnce, 'Flash danger message shown on meta API error');
	});

	test('[test-id: 61803592] Should show all three tabs when user lacks manage_solutions privilege', async function (assert) {
		stubCurrentUser({ privileges: [] });

		await renderComponent.call(this);

		assert.dom(SELECTORS.articlesTab).exists('Articles tab is rendered');
		assert.dom(SELECTORS.foldersTab).exists('Folders tab is rendered');
		assert.dom(SELECTORS.categoriesTab).exists('Categories tab is rendered');
	});

	test('[test-id: 61803593] When user lacks delete_solution, articles tab hides checkbox and actions columns', async function (assert) {
		stubCurrentUser({ privileges: ['view_solutions'] });
		set(this, 'tab', 'articles');

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.actionsColumnHeader).doesNotExist('Actions column header is hidden');
		assert.dom(SELECTORS.checkboxColumnHeader).doesNotExist('Checkbox column header is hidden');
	});

	test('[test-id: 61803561] When user has delete_solution, articles tab shows checkbox and actions columns', async function (assert) {
		stubCurrentUser(TEST_USER);
		set(this, 'tab', 'articles');

		// Table (including headers) is only rendered when rows.length > 0
		this.server.get('/api/_/solutions/articles', () => ({
			articles: [{ id: 1, title: 'Trashed Article', folder_name: '', updated_by: 'Agent', updated_at: new Date().toISOString() }],
			meta: { count: 1, page: 1, per_page: 30 }
		}));

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.actionsColumnHeader).exists('Actions column header is shown');
		assert.dom(SELECTORS.checkboxColumnHeader).exists('Checkbox column header is shown');
	});

	test('[test-id: 61803594] When user lacks manage_solutions, folders tab hides actions column', async function (assert) {
		stubCurrentUser({ privileges: ['view_solutions'] });
		set(this, 'tab', 'folders');

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.actionsColumnHeader).doesNotExist('Actions column header is hidden');
	});

	test('[test-id: 61803570, 61803559] Badge shows 99+ for counts exceeding 99', async function (assert) {
		this.server.get('/api/_/solutions/trash/meta', () => ({
			count: { articles: 150, folders: 100, categories: 0 }
		}));

		await renderComponent.call(this);

		const badges = this.element.querySelectorAll(SELECTORS.badgeCount);
		assert.ok(badges.length >= 1, 'Badges are rendered');
		assert.strictEqual(badges[0].textContent.trim(), '99+', 'Articles badge shows 99+ for count > 99');
	});

	test('[test-id: 61803572] Requests meta API with language param when solutions is multilingual and non-default language', async function (assert) {
		stubCurrentAccount({ features: ['kbase_multilingual'] });
		const solutions = this.owner.lookup('service:solutions');
		solutions.supportedLang = ['ar'];
		solutions.defaultLang = 'en';
		solutions.currentLang = 'ar';

		let metaRequestUrl = null;
		this.server.get('/api/_/solutions/trash/meta', (schema, request) => {
			metaRequestUrl = request.url;
			return { count: { articles: 2, folders: 0, categories: 0 } };
		});

		await renderComponent.call(this);

		assert.ok(metaRequestUrl, 'Meta API was called');
		assert.ok(metaRequestUrl.includes('language=ar'), 'Meta request includes language=ar query param');
	});

	test('[test-id: 61803572] refreshOnLanguageChange re-fetches meta when solutions.currentLang changes', async function (assert) {
		let metaCallCount = 0;
		this.server.get('/api/_/solutions/trash/meta', () => {
			metaCallCount += 1;
			return { count: { articles: 1, folders: 0, categories: 0 } };
		});

		await renderComponent.call(this);
		await settled();

		assert.strictEqual(metaCallCount, 1, 'Meta API called once on initial render');

		stubCurrentAccount({ features: ['kbase_multilingual'] });
		const solutions = this.owner.lookup('service:solutions');
		solutions.supportedLang = ['ar'];
		solutions.defaultLang = 'en';
		solutions.currentLang = 'ar';

		await settled();

		assert.strictEqual(metaCallCount, 2, 'Meta API called again when currentLang changed (refreshOnLanguageChange)');
	});
});
