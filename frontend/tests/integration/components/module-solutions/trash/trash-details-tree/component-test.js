import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { render, click, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	treeContainer: '.trash-details-tree-hierarchy',
	treeList: '.trash-details-tree-list',
	folderNode: '[data-test-id="folder-tree-node-folder"]',
	fileNode: '[data-test-id="folder-tree-node-file"]',
	accordionHeader: '.accordion-header',
	itemTitle: '.item-title',
	expandedItem: '.trash-details-tree-item-expanded',
	emptyItem: '.trash-details-tree-item-empty',
	emptyLabel: '.empty-label',
	shimmer: '.shimmer-loader-wrapper',
	accordionPanel: '.accordion-panel',
	folderEmptyMessage: '.accordion-panel .empty-label'
};

module('Integration | Component | module-solutions/trash/trash-details-tree/component', function (hooks) {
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
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	module('Hierarchy mode', function () {
		test('[test-id: 61803562] Renders hierarchy mode with nodes', async function (assert) {
			set(this, 'nodes', [
				{ id: 1, name: 'Folder A', type: 'folder' },
				{ id: 2, name: 'Article B', type: 'file' }
			]);
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', this.sinon.stub());
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', this.sinon.stub());
			set(this, 'onLoadChildren', this.sinon.stub().resolves([]));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@nodes={{this.nodes}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			assert.dom(SELECTORS.treeContainer).exists('Tree container rendered in hierarchy mode');
			assert.dom(SELECTORS.folderNode).exists({ count: 1 }, 'One folder node rendered');
			assert.dom(SELECTORS.fileNode).exists({ count: 1 }, 'One file node rendered');
		});

		test('[test-id: 61803562] Clicking a folder triggers onToggleExpand', async function (assert) {
			const onToggleExpand = this.sinon.stub();
			set(this, 'nodes', [
				{ id: 1, name: 'Folder A', type: 'folder' },
				{ id: 2, name: 'Folder B', type: 'folder' }
			]);
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', onToggleExpand);
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', this.sinon.stub());
			set(this, 'onLoadChildren', this.sinon.stub().resolves([]));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@nodes={{this.nodes}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			const folderHeaders = this.element.querySelectorAll(`${SELECTORS.folderNode} ${SELECTORS.accordionHeader}`);
			await click(folderHeaders[0]);

			assert.ok(onToggleExpand.calledOnce, 'onToggleExpand called when folder clicked');
			assert.strictEqual(onToggleExpand.firstCall.args[0], 1, 'Called with correct folder id');
		});

		test('[test-id: 61803562] Clicking a file triggers onFileClick', async function (assert) {
			const onFileClick = this.sinon.stub();
			set(this, 'nodes', [
				{ id: 1, name: 'Article A', type: 'file' }
			]);
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', this.sinon.stub());
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', onFileClick);
			set(this, 'onLoadChildren', this.sinon.stub().resolves([]));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@nodes={{this.nodes}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			await click(`${SELECTORS.fileNode} ${SELECTORS.accordionHeader}`);

			assert.ok(onFileClick.calledOnce, 'onFileClick called when file node clicked');
			assert.strictEqual(onFileClick.firstCall.args[0].id, 1, 'Called with correct file node');
		});

		test('[test-id: 61803571] Keyboard navigation (Enter) triggers click', async function (assert) {
			const onFileClick = this.sinon.stub();
			set(this, 'nodes', [
				{ id: 1, name: 'Article A', type: 'file' }
			]);
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', this.sinon.stub());
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', onFileClick);
			set(this, 'onLoadChildren', this.sinon.stub().resolves([]));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@nodes={{this.nodes}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			const fileHeader = this.element.querySelector(`${SELECTORS.fileNode} ${SELECTORS.accordionHeader}`);
			await triggerKeyEvent(fileHeader, 'keydown', 'Enter');

			assert.ok(onFileClick.calledOnce, 'onFileClick called via Enter key');
		});

		test('[test-id: 61803571] Keyboard navigation (Space) triggers click', async function (assert) {
			const onToggleExpand = this.sinon.stub();
			set(this, 'nodes', [
				{ id: 1, name: 'Folder A', type: 'folder' }
			]);
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', onToggleExpand);
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', this.sinon.stub());
			set(this, 'onLoadChildren', this.sinon.stub().resolves([]));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@nodes={{this.nodes}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			const folderHeader = this.element.querySelector(`${SELECTORS.folderNode} ${SELECTORS.accordionHeader}`);
			await triggerKeyEvent(folderHeader, 'keydown', ' ');

			assert.ok(onToggleExpand.calledOnce, 'onToggleExpand called via Space key');
		});

		test('[test-id: 61803562] Empty folder shows with empty label', async function (assert) {
			set(this, 'nodes', [
				{ id: 1, name: 'Empty Folder', type: 'folder' }
			]);
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', [1]);
			set(this, 'onToggleExpand', this.sinon.stub());
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', this.sinon.stub());
			set(this, 'onLoadChildren', this.sinon.stub().resolves([]));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@nodes={{this.nodes}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			assert.dom(SELECTORS.emptyItem).exists('Folder is rendered with empty state class');
			assert.dom(`${SELECTORS.folderNode} ${SELECTORS.emptyLabel}`).exists('Empty label is displayed');
		});

		test('[test-id: 61803562] Should not trigger onToggleExpand when clicking an empty folder', async function (assert) {
			const onToggleExpand = this.sinon.stub();
			set(this, 'nodes', [
				{ id: 1, name: 'Empty Folder', type: 'folder' }
			]);
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', [1]);
			set(this, 'onToggleExpand', onToggleExpand);
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', this.sinon.stub());
			set(this, 'onLoadChildren', this.sinon.stub().resolves([]));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@nodes={{this.nodes}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			await click(`${SELECTORS.folderNode} ${SELECTORS.accordionHeader}`);

			assert.notOk(onToggleExpand.called, 'onToggleExpand was NOT called for empty folder');
		});

		test('[test-id: 61803562] Should do nothing when file clicked without @onFileClick', async function (assert) {
			const windowOpenStub = this.sinon.stub(window, 'open');
			set(this, 'nodes', [
				{ id: 42, name: 'Article A', type: 'file' }
			]);
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', this.sinon.stub());
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onLoadChildren', this.sinon.stub().resolves([]));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@nodes={{this.nodes}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			await click(`${SELECTORS.fileNode} ${SELECTORS.accordionHeader}`);

			assert.notOk(windowOpenStub.called, 'window.open is not called without @onFileClick');
		});
	});

	module('Parent folder loading (maybeLoadParentChildren)', function () {
		test('[test-id: 61803562] Should load and render children when parentFolderId is provided', async function (assert) {
			const onLoadChildren = this.sinon.stub().resolves([
				{ id: 101, name: 'Child Article 1', type: 'file' },
				{ id: 102, name: 'Child Folder', type: 'folder' }
			]);
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', this.sinon.stub());
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', this.sinon.stub());
			set(this, 'onLoadChildren', onLoadChildren);

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@parentFolderId={{1}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			assert.ok(onLoadChildren.calledOnce, 'onLoadChildren was called with parentFolderId');
			assert.strictEqual(onLoadChildren.firstCall.args[0], 1, 'Called with correct folder id');
			assert.dom(SELECTORS.fileNode).exists({ count: 1 }, 'Child article node is rendered');
			assert.dom(SELECTORS.folderNode).exists({ count: 1 }, 'Child folder node is rendered');
		});

		test('[test-id: 61803562] Should call onFolderEmpty when parent has no children', async function (assert) {
			const onFolderEmpty = this.sinon.stub();
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', this.sinon.stub());
			set(this, 'onFolderEmpty', onFolderEmpty);
			set(this, 'onFileClick', this.sinon.stub());
			set(this, 'onLoadChildren', this.sinon.stub().resolves([]));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@parentFolderId={{5}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			assert.ok(onFolderEmpty.calledOnce, 'onFolderEmpty was called');
			assert.strictEqual(onFolderEmpty.firstCall.args[0], 5, 'onFolderEmpty called with correct parentFolderId');
		});

		test('[test-id: 61803635] Should show access_denied error when load fails with 403', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', this.sinon.stub());
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', this.sinon.stub());
			set(this, 'onLoadChildren', this.sinon.stub().rejects({ status: 403 }));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@parentFolderId={{1}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			assert.ok(dangerFlash.calledOnce, 'Flash danger message shown for access denied');
			assert.dom('[data-test-id="folder-tree-node-load-error"]').exists('Error UI is displayed');
		});

		test('Should show generic error when load fails with non-403', async function (assert) {
			const dangerFlash = spyFlashMessage('danger');
			set(this, 'expandedFolderIds', []);
			set(this, 'emptyFolderIds', []);
			set(this, 'onToggleExpand', this.sinon.stub());
			set(this, 'onFolderEmpty', this.sinon.stub());
			set(this, 'onFileClick', this.sinon.stub());
			set(this, 'onLoadChildren', this.sinon.stub().rejects(new Error('Network error')));

			await render(hbs`
				<ModuleSolutions::Trash::TrashDetailsTree
					@parentFolderId={{1}}
					@expandedFolderIds={{this.expandedFolderIds}}
					@emptyFolderIds={{this.emptyFolderIds}}
					@onToggleExpand={{this.onToggleExpand}}
					@onFolderEmpty={{this.onFolderEmpty}}
					@onFileClick={{this.onFileClick}}
					@onLoadChildren={{this.onLoadChildren}}
				/>
			`);

			assert.ok(dangerFlash.calledOnce, 'Flash danger message shown for generic error');
			assert.dom('[data-test-id="folder-tree-node-load-error"]').exists('Error UI is displayed');
		});
	});
});
