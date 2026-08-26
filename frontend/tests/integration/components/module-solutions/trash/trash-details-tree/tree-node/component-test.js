import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubRouter } from 'freshservice/tests/lib/stub-router';
import { render, click, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';

const TEST_USER = { privileges: ['manage_solutions'] };
const TEST_ACCOUNT = { features: [] };

const SELECTORS = {
	accordionHeader: '.accordion-header',
	fileNode: '[data-test-id="folder-tree-node-file"]',
	folderNode: '[data-test-id="folder-tree-node-folder"]',
	expandedItem: '.trash-details-tree-item-expanded',
	emptyItem: '.trash-details-tree-item-empty',
	externalItem: '.trash-details-tree-item-external',
	emptyLabel: '.empty-label',
	accordionPanel: '.accordion-panel',
	itemTitle: '.item-title'
};

module('Integration | Component | module-solutions/trash/trash-details-tree/tree-node/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		stubRouter();
		this.sinon = getSinonContext();
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	test('[test-id: 61803562] Renders file node with correct classes and data-test-id', async function (assert) {
		set(this, 'node', { id: 10, name: 'Article A', type: 'file' });
		set(this, 'expandedFolderIds', []);
		set(this, 'emptyFolderIds', []);
		set(this, 'onRowClick', this.sinon.stub());
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		assert.dom(SELECTORS.fileNode).exists('File node has folder-tree-node-file data-test-id');
		assert.dom(SELECTORS.accordionHeader).hasClass('is-file', 'Header has is-file class');
		assert.dom(SELECTORS.itemTitle).hasText('Article A', 'Shows node name');
	});

	test('[test-id: 61803562] Renders folder node with correct data-test-id', async function (assert) {
		set(this, 'node', { id: 1, name: 'Folder A', type: 'folder' });
		set(this, 'expandedFolderIds', []);
		set(this, 'emptyFolderIds', []);
		set(this, 'onRowClick', this.sinon.stub());
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		assert.dom(SELECTORS.folderNode).exists('Folder node has folder-tree-node-folder data-test-id');
		assert.dom(SELECTORS.itemTitle).hasText('Folder A', 'Shows folder name');
	});

	test('[test-id: 61803562] Renders expanded folder with expanded class and chevron', async function (assert) {
		set(this, 'node', { id: 1, name: 'Folder A', type: 'folder' });
		set(this, 'expandedFolderIds', [1]);
		set(this, 'emptyFolderIds', []);
		set(this, 'onRowClick', this.sinon.stub());
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		assert.dom(SELECTORS.expandedItem).exists('Item has trash-details-tree-item-expanded class');
		assert.dom('.accordion-panel').exists('Nested tree panel is shown when expanded');
	});

	test('[test-id: 61803562] Renders empty folder with empty class and label', async function (assert) {
		set(this, 'node', { id: 1, name: 'Empty Folder', type: 'folder' });
		set(this, 'expandedFolderIds', []);
		set(this, 'emptyFolderIds', [1]);
		set(this, 'onRowClick', this.sinon.stub());
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		assert.dom(SELECTORS.emptyItem).exists('Item has trash-details-tree-item-empty class');
		assert.dom(SELECTORS.emptyLabel).exists('Empty label is displayed');
		assert.dom(SELECTORS.accordionHeader).hasClass('is-file', 'Empty folder header has is-file style');
	});

	test('[test-id: 61803562] Renders external article with external class and default cursor behavior', async function (assert) {
		set(this, 'node', { id: 20, name: 'External Article', type: 'file', url: 'https://example.com' });
		set(this, 'expandedFolderIds', []);
		set(this, 'emptyFolderIds', []);
		const onRowClick = this.sinon.stub();
		set(this, 'onRowClick', onRowClick);
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		assert.dom(SELECTORS.externalItem).exists('Item has trash-details-tree-item-external class');
		await click(`${SELECTORS.fileNode} ${SELECTORS.accordionHeader}`);
		assert.notOk(onRowClick.called, 'onRowClick is not called when clicking external article');
	});

	test('[test-id: 61803562] Renders more-items-node with correct class and message', async function (assert) {
		set(this, 'node', { type: 'more-items-node', messageKey: 'more_articles_in_folder', count: 5 });
		set(this, 'expandedFolderIds', []);
		set(this, 'emptyFolderIds', []);
		set(this, 'onRowClick', this.sinon.stub());
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		assert.dom(SELECTORS.accordionHeader).hasClass('more-items-node', 'Header has more-items-node class');
	});

	test('[test-id: 61803562] Clicking file node calls onRowClick with node', async function (assert) {
		const node = { id: 42, name: 'Article B', type: 'file' };
		set(this, 'node', node);
		set(this, 'expandedFolderIds', []);
		set(this, 'emptyFolderIds', []);
		const onRowClick = this.sinon.stub();
		set(this, 'onRowClick', onRowClick);
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		await click(`${SELECTORS.fileNode} ${SELECTORS.accordionHeader}`);
		assert.ok(onRowClick.calledOnce, 'onRowClick called when file node clicked');
		assert.strictEqual(onRowClick.firstCall.args[0], node, 'Called with node');
	});

	test('[test-id: 61803571] Keydown Enter triggers handleRowClick and calls onRowClick', async function (assert) {
		const node = { id: 7, name: 'Article C', type: 'file' };
		set(this, 'node', node);
		set(this, 'expandedFolderIds', []);
		set(this, 'emptyFolderIds', []);
		const onRowClick = this.sinon.stub();
		set(this, 'onRowClick', onRowClick);
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		const header = this.element.querySelector(`${SELECTORS.fileNode} ${SELECTORS.accordionHeader}`);
		await triggerKeyEvent(header, 'keydown', 'Enter');
		assert.ok(onRowClick.calledOnce, 'onRowClick called via Enter key');
	});

	test('[test-id: 61803571] Keydown Space triggers handleRowClick', async function (assert) {
		const node = { id: 2, name: 'Folder B', type: 'folder' };
		set(this, 'node', node);
		set(this, 'expandedFolderIds', []);
		set(this, 'emptyFolderIds', []);
		const onRowClick = this.sinon.stub();
		set(this, 'onRowClick', onRowClick);
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		const header = this.element.querySelector(`${SELECTORS.folderNode} ${SELECTORS.accordionHeader}`);
		await triggerKeyEvent(header, 'keydown', ' ');
		assert.ok(onRowClick.calledOnce, 'onRowClick called via Space key');
	});

	test('[test-id: 61803571] Keydown on external article does not call onRowClick', async function (assert) {
		set(this, 'node', { id: 99, name: 'External', type: 'file', url: 'https://x.com' });
		set(this, 'expandedFolderIds', []);
		set(this, 'emptyFolderIds', []);
		const onRowClick = this.sinon.stub();
		set(this, 'onRowClick', onRowClick);
		set(this, 'onLoadChildren', this.sinon.stub().resolves([]));
		set(this, 'onToggleExpand', this.sinon.stub());
		set(this, 'onFolderEmpty', this.sinon.stub());
		set(this, 'onFileClick', this.sinon.stub());

		await render(hbs`
			<ModuleSolutions::Trash::TrashDetailsTree::TreeNode
				@node={{this.node}}
				@expandedFolderIds={{this.expandedFolderIds}}
				@emptyFolderIds={{this.emptyFolderIds}}
				@onRowClick={{this.onRowClick}}
				@onLoadChildren={{this.onLoadChildren}}
				@onToggleExpand={{this.onToggleExpand}}
				@onFolderEmpty={{this.onFolderEmpty}}
				@onFileClick={{this.onFileClick}}
			/>
		`);

		const header = this.element.querySelector(`${SELECTORS.fileNode} ${SELECTORS.accordionHeader}`);
		await triggerKeyEvent(header, 'keydown', 'Enter');
		assert.notOk(onRowClick.called, 'onRowClick not called for external article on Enter');
	});
});
