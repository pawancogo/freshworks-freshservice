import sinon from 'sinon';
import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { render, click, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';
import { Response } from 'miragejs';
import { setComponentTemplate } from '@ember/component';
import templateOnly from '@ember/component/template-only';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: [],
	isSolutionFolderHierarchyAllowed: false
};

const SELECTORS = {
	modal: '.trash-item-details-modal',
	title: '[data-test-id="details-modal-title"]',
	restoreBtn: '[data-test-id="folder-location-restore"]',
	closeBtn: '.trash-item-details-modal .ember-modal-close',
	shimmer: '[data-test-id="folder-preview-initial-loading"]',
	loadError: '[data-test-id="folder-preview-load-error"]',
	summary: '.summary',
	categoryName: '.summary .category-name',
	contents: '.summary .contents',
	folderTree: '.folder-tree',
	noContent: '.no-content',
	treeNodeFolder: '[data-test-id="folder-tree-node-folder"]',
	treeNodeFile: '[data-test-id="folder-tree-node-file"]',
	restoreModal: '.solution-restore-confirm-modal'
};

function createMockTrashItemDetailsModal(owner, overrides = {}) {
	const ComponentClass = owner.factoryFor('component:module-solutions/trash/trash-item-details-modal').class;
	const component = Object.create(ComponentClass.prototype);

	const args = {
		type: 'categories',
		rowData: { id: 100, name: 'Test Category' },
		onRestore: sinon.stub(),
		...overrides.args
	};

	Object.defineProperty(component, 'args', { get: () => args, enumerable: true, configurable: true });

	component.fetch = overrides.fetch || { request: sinon.stub().resolves({}) };
	component.flashMessages = overrides.flashMessages || { danger: sinon.stub() };
	component.intl = overrides.intl || { t: sinon.stub().returns('translated') };
	component.currentAccount = overrides.currentAccount || { isSolutionFolderHierarchyAllowed: false };
	component.router = overrides.router || { urlFor: sinon.stub().returns('/solutions/articles/1') };
	component.solutions = overrides.solutions || { hasMultiLingual: false, isDefaultLanguage: true, currentLang: 'en' };

	component.treeData = overrides.treeData ?? [];
	component.expandedFolderIds = overrides.expandedFolderIds ?? [];
	component.emptyFolderIds = overrides.emptyFolderIds ?? [];
	component.totalFolders = overrides.totalFolders ?? 0;
	component.totalArticles = overrides.totalArticles ?? 0;
	component.isCategoryDeleted = overrides.isCategoryDeleted ?? false;
	component.restoreModal = overrides.restoreModal ?? false;
	component._folderChildrenCache = overrides._folderChildrenCache ?? new Map();

	return component;
}

module('Integration | Component | module-solutions/trash/trash-item-details-modal/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		stubRouter();

		this.sinon = getSinonContext();
		this.intl = this.owner.lookup('service:intl');

		set(this, 'toggleModal', true);
		set(this, 'closeModal', this.sinon.stub());
		set(this, 'onRestore', this.sinon.stub());
		set(this, 'type', 'categories');
		set(this, 'rowData', { id: 100, name: 'Test Category' });
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::Trash::TrashItemDetailsModal
				@toggleModal={{this.toggleModal}}
				@closeModal={{this.closeModal}}
				@rowData={{this.rowData}}
				@onRestore={{this.onRestore}}
				@type={{this.type}}
		/>
	`);
	}

	module('Category details', function () {
		test('[test-id: 61803562] Renders side modal with item details for category', async function (assert) {
			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 2 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => ({
				folders: [
					{ id: 1, name: 'Folder A' },
					{ id: 2, name: 'Folder B' }
				]
			}));

			await renderComponent.call(this);

			assert.dom(SELECTORS.modal).exists('Details modal is rendered');
			assert.dom(SELECTORS.title).exists('Modal title is present');
			assert.dom(SELECTORS.restoreBtn).exists('Restore button is present in footer');
		});

		test('[test-id: 61803562] Shows tree data for category contents (folders)', async function (assert) {
			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 2 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => ({
				folders: [
					{ id: 1, name: 'Folder A' },
					{ id: 2, name: 'Folder B' }
				]
			}));

			await renderComponent.call(this);

			assert.dom(SELECTORS.summary).exists('Summary section is shown');
			assert.dom(SELECTORS.categoryName).hasText('Test Category', 'Category name is displayed');
			assert.dom(SELECTORS.treeNodeFolder).exists({ count: 2 }, 'Two folder tree nodes are rendered');
		});

		test('[test-id: 61803562] Shows no content when category has no folders', async function (assert) {
			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 0 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => ({
				folders: []
			}));

			await renderComponent.call(this);

			assert.dom(SELECTORS.noContent).exists('No content state shown for empty category');
		});

		test('Shows error state on data load failure', async function (assert) {
			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 0 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => new Response(500, {}, { error: 'Server error' }));

			const dangerFlash = spyFlashMessage('danger');
			await renderComponent.call(this);

			assert.ok(dangerFlash.calledOnce, 'Flash danger shown on data load error');
			assert.dom(SELECTORS.loadError).exists('Load error message is displayed');
		});
	});

	module('Folder details', function () {
		test('[test-id: 61803562] Renders side modal with folder data', async function (assert) {
			set(this, 'type', 'folders');
			set(this, 'rowData', { id: 50, name: 'Test Folder' });

			this.server.get('/api/_/solutions/articles/meta', () => ({
				count: { articles: 3 }
			}));
			this.server.get('/api/_/solutions/articles', () => ({
				articles: [
					{ id: 101, title: 'Art 1' },
					{ id: 102, title: 'Art 2' },
					{ id: 103, title: 'Art 3' }
				]
			}));

			await renderComponent.call(this);

			assert.dom(SELECTORS.modal).exists('Details modal rendered for folder');
			assert.dom(SELECTORS.summary).exists('Summary section is shown');
		});

		test('[test-id: 61803562] Close callback invoked', async function (assert) {
			set(this, 'type', 'folders');
			set(this, 'rowData', { id: 50, name: 'Test Folder' });

			this.server.get('/api/_/solutions/articles/meta', () => ({
				count: { articles: 0 }
			}));
			this.server.get('/api/_/solutions/articles', () => ({
				articles: []
			}));

			await renderComponent.call(this);

			assert.dom(SELECTORS.closeBtn).exists('Close button is present');
			await click(SELECTORS.closeBtn);
			assert.ok(this.closeModal.called, 'closeModal callback was called');
		});
	});

	module('Restore flow', function () {
		test('[test-id: 61803466] Restore button opens restore confirm modal', async function (assert) {
			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 1 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => ({
				folders: [{ id: 1, name: 'Folder A' }]
			}));

			await renderComponent.call(this);

			await click(SELECTORS.restoreBtn);

			assert.dom(SELECTORS.restoreModal).exists('Restore confirm modal is opened');
		});

		test('[test-id: 61803467] Should call onRestore callback after completing restore flow', async function (assert) {
			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 1 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => ({
				folders: [{ id: 1, name: 'Folder A' }]
			}));

			const RestoreConfirmModalStub = setComponentTemplate(
				hbs`<div class="solution-restore-confirm-modal">
					<button data-test-id="modal-submit" type="button" {{on "click" @afterRestore}}>Restore</button>
				</div>`,
				templateOnly()
			);
			this.owner.register('component:module-solutions/trash/restore-confirm-modal', RestoreConfirmModalStub);

			await renderComponent.call(this);

			await click(SELECTORS.restoreBtn);

			assert.dom(SELECTORS.restoreModal).exists('Restore modal is opened');

			const restoreSubmitBtn = '.solution-restore-confirm-modal [data-test-id="modal-submit"]';
			await click(restoreSubmitBtn);

			assert.ok(this.onRestore.calledOnce, 'onRestore callback was called after restore');
		});
	});

	module('Shimmer and loading states', function () {
		test('[test-id: 61803562] Should show shimmer loading state initially', async function (assert) {
			// Use a delayed response to catch the shimmer state
			let resolveRequest;
			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 1 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => {
				return new Promise((resolve) => {
					resolveRequest = resolve;
				});
			});

			// Render without awaiting settled - we want to catch the loading state
			render(hbs`
				<ModuleSolutions::Trash::TrashItemDetailsModal
					@toggleModal={{this.toggleModal}}
					@closeModal={{this.closeModal}}
					@rowData={{this.rowData}}
					@onRestore={{this.onRestore}}
					@type={{this.type}}
				/>
			`);

			// Wait a bit for the component to mount and start loading
			await new Promise(resolve => setTimeout(resolve, 100));

			assert.dom(SELECTORS.shimmer).exists('Shimmer loading state is shown while data is loading');

			// Resolve the request to allow settled() to complete
			if (resolveRequest) {
				resolveRequest({ folders: [{ id: 1, name: 'Folder A' }] });
			}
			await settled();
		});
	});

	module('Folder expand', function () {
		test('[test-id: 61803562] Should load articles when folder is expanded', async function (assert) {
			set(this, 'type', 'categories');
			set(this, 'rowData', { id: 100, name: 'Test Category' });

			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 1 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => ({
				folders: [{ id: 1, name: 'Folder A' }]
			}));

			let articlesFetchUrl = null;
			this.server.get('/api/_/solutions/articles', (schema, request) => {
				articlesFetchUrl = request.url;
				return {
					articles: [
						{ id: 201, title: 'Article in Folder' }
					]
				};
			});

			await renderComponent.call(this);

			// Click on the folder to expand it
			const folderHeaderSelector = `${SELECTORS.treeNodeFolder} .accordion-header`;
			assert.dom(folderHeaderSelector).exists('Folder tree node is present');
			await click(folderHeaderSelector);

			assert.ok(articlesFetchUrl, 'Articles API was called to load folder children');
			assert.ok(articlesFetchUrl.includes('folder_id=1'), 'Fetched articles for the correct folder');
		});

		test('[test-id: 61803562] Should collapse folder when expand returns no articles', async function (assert) {
			set(this, 'type', 'categories');
			set(this, 'rowData', { id: 100, name: 'Test Category' });

			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 1 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => ({
				folders: [{ id: 1, name: 'Folder A' }]
			}));
			this.server.get('/api/_/solutions/articles', () => ({
				articles: []
			}));

			await renderComponent.call(this);

			const folderHeaderSelector = `${SELECTORS.treeNodeFolder} .accordion-header`;
			assert.dom(folderHeaderSelector).exists('Folder tree node is present');
			await click(folderHeaderSelector);

			// After loading empty children, onFolderEmpty is called and folder is shown as empty (not expanded)
			const expandedItems = this.element.querySelectorAll('.trash-details-tree-item-expanded');
			assert.strictEqual(expandedItems.length, 0, 'No folders remain expanded after empty load');
		});

		test('[test-id: 61803562] Should show error flash when folder expand fails', async function (assert) {
			set(this, 'type', 'categories');
			set(this, 'rowData', { id: 100, name: 'Test Category' });

			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 1 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => ({
				folders: [{ id: 1, name: 'Folder A' }]
			}));
			this.server.get('/api/_/solutions/articles', () => new Response(500, {}, { error: 'Server error' }));

			const dangerFlash = spyFlashMessage('danger');
			await renderComponent.call(this);

			const folderHeaderSelector = `${SELECTORS.treeNodeFolder} .accordion-header`;
			assert.dom(folderHeaderSelector).exists('Folder tree node is present');
			await click(folderHeaderSelector);

			assert.ok(dangerFlash.calledOnce, 'Flash danger message shown on folder expand error');
		});
	});

	module('Hierarchy mode', function () {
		test('[test-id: 61803562] Should render hierarchy tree when isSolutionFolderHierarchyAllowed is true', async function (assert) {
			// Re-register currentAccount with hierarchy allowed
			stubCurrentAccount({
				...TEST_ACCOUNT,
				isSolutionFolderHierarchyAllowed: true
			});

			set(this, 'type', 'folders');
			set(this, 'rowData', { id: 50, name: 'Test Folder' });

			this.server.get('/api/_/solutions/articles/meta', () => ({
				count: { articles: 2 }
			}));
			this.server.get('/api/_/solutions/entities', () => ({
				entity: [
					{ id: 1, name: 'Sub Folder', type: 'folder' },
					{ id: 2, title: 'An Article', type: 'file' }
				]
			}));

			await renderComponent.call(this);

			assert.dom(SELECTORS.modal).exists('Details modal is rendered in hierarchy mode');
			assert.dom(SELECTORS.summary).exists('Summary section is shown');
		});
	});

	module('File click', function () {
		test('[test-id: 61803562] Should open article URL in new tab when file node is clicked', async function (assert) {
			set(this, 'type', 'categories');
			set(this, 'rowData', { id: 100, name: 'Test Category' });

			this.server.get('/api/_/solutions/folders/meta', () => ({
				count: { folders: 1 },
				category_deleted: false
			}));
			this.server.get('/api/_/solutions/folders', () => ({
				folders: [
					{ id: 1, name: 'Folder A' }
				]
			}));
			this.server.get('/api/_/solutions/articles', () => ({
				articles: [
					{ id: 201, title: 'Article One' }
				]
			}));

			const windowOpenStub = this.sinon.stub(window, 'open');

			await renderComponent.call(this);

			// Expand the folder first to load articles
			const folderHeaderSelector = `${SELECTORS.treeNodeFolder} .accordion-header`;
			assert.dom(folderHeaderSelector).exists('Folder tree node is present');
			await click(folderHeaderSelector);

			// Now click the file node
			const fileHeaderSelector = `${SELECTORS.treeNodeFile} .accordion-header`;
			assert.dom(fileHeaderSelector).exists('File node is present after expand');
			await click(fileHeaderSelector);

			assert.ok(windowOpenStub.calledOnce, 'window.open was called to open article');
			assert.ok(windowOpenStub.firstCall.args[0].includes('solutions'), 'URL contains solutions path');
		});
	});

	module('Null id handling', function () {
		test('Should show error flash and no tree data when rowData has null id', async function (assert) {
			set(this, 'rowData', { id: null, name: 'Invalid Item' });

			const dangerFlash = spyFlashMessage('danger');
			await renderComponent.call(this);

			assert.ok(dangerFlash.calledOnce, 'Flash danger shown for null id');
			// With null id, no tree data is loaded, should show no-content or stay empty
			assert.dom(SELECTORS.loadError).doesNotExist('No load error - just empty state');
		});
	});

	module('Class method coverage', function () {
		test('[test-id: 61803562] metaUrl returns correct URLs by type and id', function (assert) {
			let component = createMockTrashItemDetailsModal(this.owner, {
				args: { type: 'folders', rowData: { id: 55 } }
			});
			assert.strictEqual(
				component.metaUrl,
				'solutions/articles/meta?folder_id=55&filter=trash',
				'folders type uses folder meta URL'
			);

			component = createMockTrashItemDetailsModal(this.owner, {
				args: { type: 'categories', rowData: { id: 77 } }
			});
			assert.strictEqual(
				component.metaUrl,
				'solutions/folders/meta?category_id=77&filter=trash',
				'categories type uses category meta URL'
			);

			component = createMockTrashItemDetailsModal(this.owner, {
				args: { rowData: { id: null } }
			});
			assert.strictEqual(component.metaUrl, null, 'returns null when id is missing');
		});

		test('[test-id: 61803562] loadMeta sets counts', async function (assert) {
			const fetchStub = {
				request: sinon.stub().resolves({
					count: { folders: 3, articles: 4 }
				})
			};
			const component = createMockTrashItemDetailsModal(this.owner, { fetch: fetchStub });

			await component.loadMeta();

			assert.strictEqual(component.totalFolders, 3, 'sets totalFolders');
			assert.strictEqual(component.totalArticles, 4, 'sets totalArticles');
		});

		test('[test-id: 61803562] loadMeta handles errors with defaults', async function (assert) {
			const fetchStub = { request: sinon.stub().rejects(new Error('fail')) };
			const component = createMockTrashItemDetailsModal(this.owner, { fetch: fetchStub });

			await component.loadMeta();

			assert.strictEqual(component.totalFolders, 0, 'totalFolders defaults to 0');
			assert.strictEqual(component.totalArticles, 0, 'totalArticles defaults to 0');
		});

		test('[test-id: 61803562] loadFolderChildrenWithCache caches by folder id (hierarchy false uses fetchArticles)', async function (assert) {
			const component = createMockTrashItemDetailsModal(this.owner);
			const nodes = [{ id: 1, name: 'Art', type: 'file' }];
			component.fetchArticles = sinon.stub().resolves(nodes);

			const first = await component.loadFolderChildrenWithCache(10);
			const second = await component.loadFolderChildrenWithCache(10);

			assert.deepEqual(first, nodes, 'returns fetched nodes first time');
			assert.deepEqual(second, nodes, 'returns cached nodes second time');
			assert.ok(component.fetchArticles.calledOnce, 'fetchArticles called once for same id when hierarchy disabled');
		});

		test('[test-id: 61803562] loadFolderChildrenWithCache uses fetchEntities when hierarchy allowed', async function (assert) {
			const component = createMockTrashItemDetailsModal(this.owner, {
				currentAccount: { isSolutionFolderHierarchyAllowed: true }
			});
			const nodes = [{ id: 1, name: 'Sub', type: 'folder' }];
			component.fetchEntities = sinon.stub().resolves(nodes);

			const result = await component.loadFolderChildrenWithCache(20);

			assert.deepEqual(result, nodes, 'returns fetched nodes');
			assert.ok(component.fetchEntities.calledOnce, 'fetchEntities called when hierarchy enabled');
		});

		test('[test-id: 61803562] toggleFolderExpanded expands and collapses with siblings', function (assert) {
			const component = createMockTrashItemDetailsModal(this.owner, {
				expandedFolderIds: [1, 2]
			});

			component.toggleFolderExpanded(2);
			assert.deepEqual(component.expandedFolderIds, [1], 'collapses when already expanded');

			component.toggleFolderExpanded(3, [1]);
			assert.deepEqual(component.expandedFolderIds, [3], 'expands and drops sibling ids');
		});

		test('[test-id: 61803562] onFolderEmpty updates tracking arrays', function (assert) {
			const component = createMockTrashItemDetailsModal(this.owner, {
				expandedFolderIds: [1, 2],
				emptyFolderIds: [9]
			});

			component.onFolderEmpty(1);
			assert.deepEqual(component.expandedFolderIds, [2], 'empty removes only the target expanded id');
			assert.deepEqual(component.emptyFolderIds, [9, 1], 'empty adds folder to empty list');
		});

		test('[test-id: 61803562] restore flow actions toggle modal and call onRestore', function (assert) {
			const onRestore = sinon.stub();
			const component = createMockTrashItemDetailsModal(this.owner, {
				args: { onRestore }
			});

			component.openRestoreModal();
			assert.ok(component.restoreModal, 'openRestoreModal sets restoreModal true');

			component.closeRestoreModal();
			assert.notOk(component.restoreModal, 'closeRestoreModal sets restoreModal false');

			component.restoreModal = true;
			component.afterRestore();
			assert.notOk(component.restoreModal, 'afterRestore closes modal');
			assert.ok(onRestore.calledOnce, 'afterRestore calls onRestore');
		});

		test('[test-id: 61803562] onFileClick opens article url when id is present', function (assert) {
			const windowOpenStub = sinon.stub(window, 'open');
			const routerStub = { urlFor: sinon.stub().returns('/solutions/articles/99') };
			const component = createMockTrashItemDetailsModal(this.owner, { router: routerStub });

			component.onFileClick({ id: 99 });
			assert.ok(routerStub.urlFor.calledOnce, 'urlFor called');
			assert.ok(windowOpenStub.calledOnce, 'window.open called');
			assert.strictEqual(windowOpenStub.firstCall.args[0], '/solutions/articles/99', 'opens url');

			windowOpenStub.restore();
		});

		test('[test-id: 61803562] onFileClick does nothing without id', function (assert) {
			const windowOpenStub = sinon.stub(window, 'open');
			const routerStub = { urlFor: sinon.stub().returns('/solutions/articles/99') };
			const component = createMockTrashItemDetailsModal(this.owner, { router: routerStub });

			component.onFileClick({});
			assert.notOk(routerStub.urlFor.called, 'urlFor not called');
			assert.notOk(windowOpenStub.called, 'window.open not called');

			windowOpenStub.restore();
		});

		test('languageFilter returns language query param when multilingual and not default language', function (assert) {
			const component = createMockTrashItemDetailsModal(this.owner, {
				solutions: { hasMultiLingual: true, isDefaultLanguage: false, currentLang: 'fr' }
			});

			assert.strictEqual(component.languageFilter, '&language=fr', 'returns language filter param for non-default multilingual');
		});
	});
});
