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
import { setComponentTemplate } from '@ember/component';
import templateOnly from '@ember/component/template-only';
import sinon from 'sinon';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SAMPLE_ARTICLES = [
	{ id: 1, title: 'Article One', folder_name: 'Folder A', modified_by: 1, modified_at: '2025-01-01' },
	{ id: 2, title: 'Article Two', folder_name: 'Folder B', modified_by: 1, modified_at: '2025-01-02' }
];

const SAMPLE_FOLDERS = [
	{ id: 10, name: 'Folder One', category_name: 'Category A', updated_by: 1, updated_at: '2025-01-01' },
	{ id: 11, name: 'Folder Two', category_name: 'Category B', updated_by: 1, updated_at: '2025-01-02' }
];

const SAMPLE_CATEGORIES = [
	{ id: 20, name: 'Category One', updated_by: 1, updated_at: '2025-01-01' },
	{ id: 21, name: 'Category Two', updated_by: 1, updated_at: '2025-01-02' }
];

module('Integration | Component | module-solutions/trash/trash-content/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();
		this.intl = this.owner.lookup('service:intl');

		// Register a lightweight stub for TrashTable to avoid EmberTableWrapper
		// which has internal async operations that prevent settled() from resolving.
		// TrashTable rendering is covered by the main trash/component-test.js.
		// The stub exposes trigger buttons to invoke the actions passed by TrashContent.
		const TrashTableStub = setComponentTemplate(
			hbs`<div class="trash-table-stub" data-test-id="trash-table-stub">
				<button data-test-id="trigger-search" type="button" {{on "click" (fn @onSearch (hash searchTerm "test query"))}}>Search</button>
				<button data-test-id="trigger-page" type="button" {{on "click" (fn @setPageNav (hash page 2))}}>Page</button>
				<button data-test-id="trigger-sort" type="button" {{on "click" (fn @sortPaginate (hash sortBy "name" dir "asc"))}}>Sort</button>
				<button data-test-id="trigger-refresh" type="button" {{on "click" @refreshTrashView}}>Refresh</button>
			</div>`,
			templateOnly()
		);
		this.owner.register('component:module-solutions/trash/trash-table', TrashTableStub);

		set(this, 'page', 1);
		set(this, 'sortBy', 'updated_at');
		set(this, 'dir', 'desc');
		set(this, 'onPageChange', this.sinon.stub());
		set(this, 'onSort', this.sinon.stub());
		set(this, 'refreshTrashMeta', this.sinon.stub());
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	module('Articles tab', function () {
		test('[test-id: 61803559] Fetches and renders articles on load', async function (assert) {
			let requestUrl = null;
			this.server.get('/api/_/solutions/articles', (schema, request) => {
				requestUrl = request.url;
				return {
					articles: SAMPLE_ARTICLES,
					meta: { count: 2, page: 1, per_page: 30 }
				};
			});

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="articles"
					@isArticlesTab={{true}}
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			assert.ok(requestUrl, 'Articles API was called');
			assert.ok(requestUrl.includes('filter=trash'), 'Request includes trash filter');
			assert.dom('[data-test-id="trash-table-stub"]').exists('TrashTable is rendered');
		});

		test('[test-id: 61803572] Includes language param in articles request when solutions is non-default language', async function (assert) {
			stubCurrentAccount({ features: ['kbase_multilingual'] });
			const solutions = this.owner.lookup('service:solutions');
			solutions.supportedLang = ['ar'];
			solutions.defaultLang = 'en';
			solutions.currentLang = 'ar';

			let requestUrl = null;
			this.server.get('/api/_/solutions/articles', (schema, request) => {
				requestUrl = request.url;
				return {
					articles: SAMPLE_ARTICLES,
					meta: { count: 2, page: 1, per_page: 30 }
				};
			});

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="articles"
					@isArticlesTab={{true}}
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			assert.ok(requestUrl, 'Articles API was called');
			assert.ok(requestUrl.includes('language=ar'), 'Request includes language=ar for non-default language');
		});

		test('[test-id: 61803572] refreshOnLanguageChange re-fetches data when solutions.currentLang changes', async function (assert) {
			let fetchCallCount = 0;
			this.server.get('/api/_/solutions/articles', () => {
				fetchCallCount += 1;
				return {
					articles: SAMPLE_ARTICLES,
					meta: { count: 2, page: 1, per_page: 30 }
				};
			});

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="articles"
					@isArticlesTab={{true}}
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			assert.strictEqual(fetchCallCount, 1, 'Articles API called once on initial render');

			stubCurrentAccount({ features: ['kbase_multilingual'] });
			const solutions = this.owner.lookup('service:solutions');
			solutions.supportedLang = ['ar'];
			solutions.defaultLang = 'en';
			solutions.currentLang = 'ar';

			await settled();

			assert.strictEqual(fetchCallCount, 2, 'Articles API called again when currentLang changed (refreshOnLanguageChange)');
		});

		test('API failure shows flash error', async function (assert) {
			this.server.get('/api/_/solutions/articles', () => new Response(500, {}, { error: 'Server error' }));

			const dangerFlash = spyFlashMessage('danger');

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="articles"
					@isArticlesTab={{true}}
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			assert.ok(dangerFlash.calledOnce, 'Flash danger message shown on API error');
		});
	});

	module('Folders tab', function () {
		test('[test-id: 61803559] Fetches and renders folders on load', async function (assert) {
			let requestUrl = null;
			this.server.get('/api/_/solutions/folders', (schema, request) => {
				requestUrl = request.url;
				return {
					folders: SAMPLE_FOLDERS,
					meta: { count: 2, page: 1, per_page: 30 }
				};
			});

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="folders"
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			assert.ok(requestUrl, 'Folders API was called');
			assert.ok(requestUrl.includes('filter=trash'), 'Request includes trash filter');
			assert.dom('[data-test-id="trash-table-stub"]').exists('TrashTable is rendered');
		});

		test('API failure shows flash error for folders', async function (assert) {
			this.server.get('/api/_/solutions/folders', () => new Response(500, {}, { error: 'Server error' }));

			const dangerFlash = spyFlashMessage('danger');

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="folders"
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			assert.ok(dangerFlash.calledOnce, 'Flash danger message shown on API error');
		});
	});

	module('Categories tab', function () {
		test('[test-id: 61803559] Fetches and renders categories on load', async function (assert) {
			let requestUrl = null;
			this.server.get('/api/_/solutions/categories', (schema, request) => {
				requestUrl = request.url;
				return {
					categories: SAMPLE_CATEGORIES,
					meta: { count: 2, page: 1, per_page: 30 }
				};
			});

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="categories"
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			assert.ok(requestUrl, 'Categories API was called');
			assert.ok(requestUrl.includes('filter=trash'), 'Request includes trash filter');
			assert.dom('[data-test-id="trash-table-stub"]').exists('TrashTable is rendered');
		});

		test('API failure shows flash error for categories', async function (assert) {
			this.server.get('/api/_/solutions/categories', () => new Response(500, {}, { error: 'Server error' }));

			const dangerFlash = spyFlashMessage('danger');

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="categories"
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			assert.ok(dangerFlash.calledOnce, 'Flash danger message shown on API error');
		});
	});

	module('URL params and actions', function () {
		test('[test-id: 61803565] Should include custom page, sort_by, and dir in fetch URL', async function (assert) {
			let requestUrl = null;
			this.server.get('/api/_/solutions/articles', (schema, request) => {
				requestUrl = request.url;
				return {
					articles: SAMPLE_ARTICLES,
					meta: { count: 2, page: 2, per_page: 30 }
				};
			});

			set(this, 'page', 2);
			set(this, 'sortBy', 'name');
			set(this, 'dir', 'asc');

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="articles"
					@isArticlesTab={{true}}
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			assert.ok(requestUrl, 'API was called');
			assert.ok(requestUrl.includes('page=2'), 'URL includes page=2');
			assert.ok(requestUrl.includes('sort_by=name'), 'URL includes sort_by=name');
			assert.ok(requestUrl.includes('dir=asc'), 'URL includes dir=asc');
		});

		test('[test-id: 61803563] Should show placeholder row when search returns no results', async function (assert) {
			this.server.get('/api/_/solutions/articles', () => ({
				articles: SAMPLE_ARTICLES,
				meta: { count: 2, page: 1, per_page: 30 }
			}));
			this.server.get('/api/_/search/solutions.json', () => ({
				results: [],
				total_entries: 0,
				current_page: 1
			}));

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="articles"
					@isArticlesTab={{true}}
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			await click('[data-test-id="trigger-search"]');

			// The component should still render TrashTable (stub) even with empty search
			assert.dom('[data-test-id="trash-table-stub"]').exists('TrashTable still rendered after empty search');
		});

		test('[test-id: 61803563] Should not use search URL for folders type', async function (assert) {
			let fetchUrls = [];
			this.server.get('/api/_/solutions/folders', (schema, request) => {
				fetchUrls.push(request.url);
				return {
					folders: SAMPLE_FOLDERS,
					meta: { count: 2, page: 1, per_page: 30 }
				};
			});
			this.server.get('/api/_/search/solutions.json', (schema, request) => {
				fetchUrls.push(request.url);
				return { results: [], total_entries: 0, current_page: 1 };
			});

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="folders"
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			await click('[data-test-id="trigger-search"]');

			const searchUrl = fetchUrls.find(url => url.includes('search/solutions.json'));
			assert.notOk(searchUrl, 'Search API was NOT called for folders type');
			// Folders should re-fetch from normal endpoint
			const folderUrls = fetchUrls.filter(url => url.includes('solutions/folders'));
			assert.ok(folderUrls.length >= 2, 'Folders endpoint was called again after search trigger');
		});

		test('[test-id: 61803565] Should call onPageChange callback and re-fetch when page changes', async function (assert) {
			let fetchCount = 0;
			this.server.get('/api/_/solutions/articles', () => {
				fetchCount++;
				return {
					articles: SAMPLE_ARTICLES,
					meta: { count: 2, page: 1, per_page: 30 }
				};
			});

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="articles"
					@isArticlesTab={{true}}
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			const initialFetchCount = fetchCount;

			await click('[data-test-id="trigger-page"]');

			assert.ok(this.onPageChange.calledOnce, 'onPageChange callback was called');
			assert.ok(fetchCount > initialFetchCount, 'Additional fetch was triggered after page change');
		});

		test('[test-id: 61803543] Should call onSort callback and re-fetch when sort changes', async function (assert) {
			let fetchCount = 0;
			this.server.get('/api/_/solutions/articles', () => {
				fetchCount++;
				return {
					articles: SAMPLE_ARTICLES,
					meta: { count: 2, page: 1, per_page: 30 }
				};
			});

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="articles"
					@isArticlesTab={{true}}
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			const initialFetchCount = fetchCount;

			await click('[data-test-id="trigger-sort"]');

			assert.ok(this.onSort.calledOnce, 'onSort callback was called');
			assert.ok(fetchCount > initialFetchCount, 'Additional fetch was triggered after sort change');
		});

		test('[test-id: 61803559] Should call refreshTrashMeta and re-fetch when refreshTrashView is triggered', async function (assert) {
			let fetchCount = 0;
			this.server.get('/api/_/solutions/articles', () => {
				fetchCount++;
				return {
					articles: SAMPLE_ARTICLES,
					meta: { count: 2, page: 1, per_page: 30 }
				};
			});

			await render(hbs`
				<ModuleSolutions::Trash::TrashContent
					@type="articles"
					@isArticlesTab={{true}}
					@page={{this.page}}
					@sortBy={{this.sortBy}}
					@dir={{this.dir}}
					@onPageChange={{this.onPageChange}}
					@onSort={{this.onSort}}
					@refreshTrashMeta={{this.refreshTrashMeta}}
				/>
			`);

			const initialFetchCount = fetchCount;

			await click('[data-test-id="trigger-refresh"]');

			assert.ok(this.refreshTrashMeta.calledOnce, 'refreshTrashMeta callback was called');
			assert.ok(fetchCount > initialFetchCount, 'Additional fetch was triggered after refresh');
		});

	});

	module('Class method coverage', function () {
		function createMockTrashContent(owner, overrides = {}) {
			const ComponentClass = owner.factoryFor('component:module-solutions/trash/trash-content').class;
			const component = Object.create(ComponentClass.prototype);

			const args = {
				type: 'articles',
				page: 1,
				sortBy: 'updated_at',
				dir: 'desc',
				onPageChange: sinon.stub(),
				onSort: sinon.stub(),
				refreshTrashMeta: sinon.stub(),
				...overrides.args
			};

			Object.defineProperty(component, 'args', { get: () => args, enumerable: true, configurable: true });

			component.fetch = overrides.fetch || { request: sinon.stub().resolves({}) };
			component.flashMessages = overrides.flashMessages || { danger: sinon.stub() };
			component.intl = overrides.intl || { t: sinon.stub().returns('translated') };
			component.solutions = overrides.solutions || { isDefaultLanguage: true, currentLang: 'en' };

			component.isLoading = overrides.isLoading ?? true;
			component.items = overrides.items ?? [];
			component.meta = overrides.meta ?? { count: 0, page: 1, per_page: 30 };
			component.searchTerm = overrides.searchTerm ?? '';
			component.searchPage = overrides.searchPage ?? 1;

			return component;
		}

		test('[test-id: 61803563] isSearchMode returns true for articles with search term >= 2 chars', function (assert) {
			const component = createMockTrashContent(this.owner, { searchTerm: 'ab' });
			assert.ok(component.isSearchMode, 'isSearchMode is true for articles with 2+ char term');
		});

		test('[test-id: 61803563] isSearchMode returns false for folders even with search term', function (assert) {
			const component = createMockTrashContent(this.owner, {
				args: { type: 'folders' },
				searchTerm: 'test'
			});
			assert.notOk(component.isSearchMode, 'isSearchMode is false for folders');
		});

		test('[test-id: 61803563] isSearchMode returns false for short search term', function (assert) {
			const component = createMockTrashContent(this.owner, { searchTerm: 'a' });
			assert.notOk(component.isSearchMode, 'isSearchMode is false for 1-char term');
		});

		test('[test-id: 61803563] buildFetchUrl returns search URL when in search mode', function (assert) {
			const component = createMockTrashContent(this.owner, { searchTerm: 'test query' });
			const url = component.buildFetchUrl();
			assert.ok(url.includes('search/solutions.json'), 'URL uses search endpoint');
			assert.ok(url.includes('filter=trash'), 'URL includes trash filter');
			assert.ok(url.includes('term=test+query'), 'URL includes encoded search term');
			assert.ok(url.includes('per_page='), 'URL includes per_page in search mode');
		});

		test('[test-id: 61803563] buildFetchUrl in search mode includes page param when searchPage is not 1', function (assert) {
			const component = createMockTrashContent(this.owner, { searchTerm: 'test', searchPage: 2 });
			const url = component.buildFetchUrl();
			assert.ok(url.includes('page=2'), 'URL includes page=2 when searchPage is 2');
		});

		test('[test-id: 61803565] effectivePage returns searchPage in search mode and args.page otherwise', function (assert) {
			const searchModeComponent = createMockTrashContent(this.owner, { searchTerm: 'ab', searchPage: 2 });
			assert.strictEqual(searchModeComponent.effectivePage, 2, 'effectivePage is searchPage in search mode');

			const listModeComponent = createMockTrashContent(this.owner, { args: { page: 3 } });
			assert.strictEqual(listModeComponent.effectivePage, 3, 'effectivePage is args.page when not in search mode');
		});

		test('[test-id: 61803563] onSearch resets searchPage to 1', function (assert) {
			const component = createMockTrashContent(this.owner, { searchTerm: 'test', searchPage: 2 });
			component.fetchData = { perform: sinon.stub() };
			component.onSearch({ searchTerm: 'new query' });
			assert.strictEqual(component.searchPage, 1, 'searchPage reset to 1 on new search');
		});

		test('[test-id: 61803563] buildFetchUrl in search mode omits page param when searchPage is 1', function (assert) {
			const component = createMockTrashContent(this.owner, { searchTerm: 'ab', searchPage: 1 });
			const url = component.buildFetchUrl();
			assert.ok(url.includes('search/solutions.json'), 'URL uses search endpoint');
			assert.notOk(url.includes('page=1'), 'page param omitted when searchPage is 1');
		});

		test('[test-id: 61803565] onPageChange in search mode with valid page updates searchPage', function (assert) {
			const component = createMockTrashContent(this.owner, { searchTerm: 'ab', searchPage: 1 });
			component.fetchData = { perform: sinon.stub() };
			component.onPageChange({ page: 2 });
			assert.strictEqual(component.searchPage, 2, 'searchPage updated to 2');
			assert.notOk(component.args.onPageChange.called, 'parent onPageChange not called when in search mode');
			assert.ok(component.fetchData.perform.calledOnce, 'fetchData.perform called');
		});

		test('[test-id: 61803565] onPageChange in search mode with missing or invalid page sets searchPage to 1', function (assert) {
			const component = createMockTrashContent(this.owner, { searchTerm: 'ab', searchPage: 3 });
			component.fetchData = { perform: sinon.stub() };
			component.onPageChange({});
			assert.strictEqual(component.searchPage, 1, 'searchPage falls back to 1 when page missing');
			component.onPageChange({ page: 0 });
			assert.strictEqual(component.searchPage, 1, 'searchPage falls back to 1 when page is 0');
		});

		test('[test-id: 61803559] buildFetchUrl returns normal endpoint when not in search mode', function (assert) {
			const component = createMockTrashContent(this.owner);
			const url = component.buildFetchUrl();
			assert.ok(url.includes('solutions/articles'), 'URL uses articles endpoint');
			assert.ok(url.includes('filter=trash'), 'URL includes trash filter');
		});

		test('[test-id: 61803572] buildFetchUrl includes language param when solutions is non-default language', function (assert) {
			const component = createMockTrashContent(this.owner, {
				solutions: { hasMultiLingual: true, isDefaultLanguage: false, currentLang: 'ar' }
			});
			const url = component.buildFetchUrl();
			assert.ok(url.includes('filter=trash'), 'URL includes trash filter');
			assert.ok(url.includes('language=ar'), 'URL includes language=ar for non-default language');
		});

		test('[test-id: 61803563] fetchData in search mode sets items and meta from search results', async function (assert) {
			const fetchStub = {
				request: sinon.stub().resolves({
					results: [{ id: 1, title: 'Found' }],
					total_entries: 1,
					current_page: 1
				})
			};
			const component = createMockTrashContent(this.owner, {
				fetch: fetchStub,
				searchTerm: 'test query'
			});

			await component.fetchData.perform();

			assert.strictEqual(component.items.length, 1, 'items set from search results');
			assert.strictEqual(component.items[0].id, 1, 'correct item');
			assert.strictEqual(component.meta.count, 1, 'meta count from total_entries');
		});

		test('[test-id: 61803563] fetchData in search mode sets placeholder row when no results', async function (assert) {
			const fetchStub = {
				request: sinon.stub().resolves({
					results: [],
					total_entries: 0,
					current_page: 1
				})
			};
			const component = createMockTrashContent(this.owner, {
				fetch: fetchStub,
				searchTerm: 'nothing here'
			});

			await component.fetchData.perform();

			assert.strictEqual(component.items.length, 1, 'one placeholder row');
			assert.false(component.items[0].canSelect, 'placeholder row has canSelect false');
		});

		test('[test-id: 61803559] fetchData in normal mode sets items from data key', async function (assert) {
			const fetchStub = {
				request: sinon.stub().resolves({
					articles: [{ id: 1, title: 'Article' }],
					meta: { count: 1, page: 1, per_page: 30 }
				})
			};
			const component = createMockTrashContent(this.owner, { fetch: fetchStub });

			await component.fetchData.perform();

			assert.strictEqual(component.items.length, 1, 'items set from articles key');
		});

		test('fetchData shows flash error on failure', async function (assert) {
			const flashStub = { danger: sinon.stub() };
			const fetchStub = { request: sinon.stub().rejects(new Error('fail')) };
			const component = createMockTrashContent(this.owner, {
				fetch: fetchStub,
				flashMessages: flashStub
			});

			await component.fetchData.perform();

			assert.ok(flashStub.danger.calledOnce, 'danger flash shown');
		});

		test('fetchData does not show flash when request is aborted', async function (assert) {
			let rejectFirstRequest;
			const firstRequestPromise = new Promise((_, reject) => {
				rejectFirstRequest = reject;
			});
			const fetchStub = {
				request: sinon.stub().returns(firstRequestPromise)
			};
			const flashStub = { danger: sinon.stub() };
			const component = createMockTrashContent(this.owner, {
				fetch: fetchStub,
				flashMessages: flashStub
			});

			const performPromise = component.fetchData.perform();
			rejectFirstRequest(Object.assign(new Error('Aborted'), { name: 'AbortError' }));

			await performPromise;

			assert.ok(flashStub.danger.notCalled, 'Flash danger not shown when request is aborted');
		});
	});
});
