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

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	modal: '.folder-move-to-trash-confirm-modal',
	categoryModal: '.category-move-to-trash-confirm-modal',
	title: '.folder-move-to-trash-confirm-modal .title',
	categoryTitle: '.category-move-to-trash-confirm-modal .title',
	submitBtn: '.folder-move-to-trash-confirm-modal [data-test-id="modal-submit"]',
	cancelBtn: '.folder-move-to-trash-confirm-modal [data-test-id="modal-cancel"]',
	categoryCancelBtn: '.category-move-to-trash-confirm-modal [data-test-id="modal-cancel"]',
	warningMessage: '.folder-move-to-trash-confirm-modal .inline-messages',
	categoryWarningMessage: '.category-move-to-trash-confirm-modal .inline-messages',
};

module('Integration | Component | module-solutions/article-table/table-header/move-to-trash-confirm-modal', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();
		this.intl = this.owner.lookup('service:intl');

		set(this, 'toggleModal', true);
		set(this, 'type', 'folder');
		set(this, 'afterTrash', this.sinon.stub());

		// Mock solutions/folders/meta (no filter=trash) - counts loaded by modal when opened
		this.server.get('/api/_/solutions/folders/meta', (schema, request) => {
			this._lastMetaRequestUrl = request.url;
			return { count: { folders: 3, articles: 10 } };
		});
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader::MoveToTrashConfirmModal
				@type={{this.type}}
				@model={{this.model}}
				@toggleModal={{this.toggleModal}}
				@afterTrash={{this.afterTrash}}
			/>
		`);
	}

	test('[test-id: 61803477, 61803478] Renders modal with correct title and class for type="folder"', async function (assert) {
		set(this, 'model', { id: 1, name: 'Test Folder', destroyRecord: this.sinon.stub().resolves() });

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.modal).exists('Modal is rendered with folder-specific class');
		assert.dom(SELECTORS.title).exists('Modal title is rendered');
	});

	test('[test-id: 61803450] Renders category modal with category-specific class and title', async function (assert) {
		set(this, 'type', 'category');
		set(this, 'model', { id: 1, name: 'Test Category', destroyRecord: this.sinon.stub().resolves() });

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.categoryModal).exists('Modal is rendered with category-specific class');
		assert.dom(SELECTORS.categoryTitle).exists('Category modal title is rendered');
	});

	test('[test-id: 61803452, 61803453, 61803480] Successful move to trash calls destroyRecord and shows success flash', async function (assert) {
		const destroyStub = this.sinon.stub().resolves();
		set(this, 'model', { id: 1, name: 'Test Folder', destroyRecord: destroyStub });

		const successFlash = spyFlashMessage('success');
		await renderComponent.call(this);
		await settled();

		await click(SELECTORS.submitBtn);

		assert.ok(destroyStub.calledOnce, 'destroyRecord was called');
		assert.ok(successFlash.calledOnce, 'Success flash message was shown');
		assert.ok(this.afterTrash.calledOnce, 'afterTrash callback was invoked');
	});

	test('Failed move to trash shows error flash', async function (assert) {
		const destroyStub = this.sinon.stub().rejects(new Error('Server error'));
		set(this, 'model', { id: 1, name: 'Test Folder', destroyRecord: destroyStub });

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent.call(this);
		await settled();

		await click(SELECTORS.submitBtn);

		assert.ok(destroyStub.calledOnce, 'destroyRecord was called');
		assert.ok(dangerFlash.calledOnce, 'Danger flash message was shown on failure');
		assert.notOk(this.afterTrash.called, 'afterTrash callback was not invoked on failure');
	});

	test('[test-id: 61803453] Successful move to trash does not fail when afterTrash callback is not passed', async function (assert) {
		const destroyStub = this.sinon.stub().resolves();
		set(this, 'model', { id: 1, name: 'Test Category', destroyRecord: destroyStub });
		set(this, 'type', 'category');

		const successFlash = spyFlashMessage('success');

		await render(hbs`
			<ModuleSolutions::ArticleTable::TableHeader::MoveToTrashConfirmModal
				@type={{this.type}}
				@model={{this.model}}
				@toggleModal={{this.toggleModal}}
			/>
		`);

		await click('.category-move-to-trash-confirm-modal [data-test-id="modal-submit"]');

		assert.ok(destroyStub.calledOnce, 'destroyRecord was called');
		assert.ok(successFlash.calledOnce, 'Success flash message was shown');
	});

	test('[test-id: 61803451] Shows empty warning message when folderCount and articleCount are both 0', async function (assert) {
		this.server.get('/api/_/solutions/folders/meta', () => ({ count: { folders: 0, articles: 0 } }));
		set(this, 'model', { id: 1, name: 'Empty Folder', destroyRecord: this.sinon.stub().resolves() });

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.warningMessage).includesText('Empty Folder', 'Empty warning message is shown');
	});

	test('[test-id: 61803451, 61803478] Shows folders-only warning message when articleCount is 0', async function (assert) {
		this.server.get('/api/_/solutions/folders/meta', () => ({ count: { folders: 3, articles: 0 } }));
		set(this, 'model', { id: 1, name: 'Folder With Subfolders', destroyRecord: this.sinon.stub().resolves() });

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.warningMessage).includesText('Folder With Subfolders', 'Folders-only warning message is shown');
		assert.dom(SELECTORS.warningMessage).includesText('3', 'Folder count is displayed');
	});

	test('[test-id: 61803451] Shows articles-only warning message when folderCount is 0', async function (assert) {
		this.server.get('/api/_/solutions/folders/meta', () => ({ count: { folders: 0, articles: 5 } }));
		set(this, 'type', 'category');
		set(this, 'model', { id: 1, name: 'Category With Articles', destroyRecord: this.sinon.stub().resolves() });

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.categoryWarningMessage).includesText('Category With Articles', 'Articles-only warning message is shown');
		assert.dom(SELECTORS.categoryWarningMessage).includesText('5', 'Article count is displayed');
	});

	test('[test-id: 61803451] Fetches meta API without filter=trash', async function (assert) {
		set(this, 'model', { id: 42, name: 'Test Folder', destroyRecord: this.sinon.stub().resolves() });

		await renderComponent.call(this);
		await settled();

		assert.ok(this._lastMetaRequestUrl, 'Meta API was called');
		assert.notOk(this._lastMetaRequestUrl.includes('filter=trash'), 'Meta API must not include filter=trash');
	});

	test('[test-id: 61803455] Cancel from move-to-trash category confirmation popup leaves category unchanged', async function (assert) {
		const destroyStub = this.sinon.stub().resolves();
		set(this, 'type', 'category');
		set(this, 'model', { id: 1, name: 'Test Category', destroyRecord: destroyStub });

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.categoryModal).exists('Category modal is rendered');
		await click(SELECTORS.categoryCancelBtn);

		assert.notOk(destroyStub.called, 'destroyRecord was NOT called when cancel is clicked');
		assert.notOk(this.afterTrash.called, 'afterTrash was NOT called when cancel is clicked');
	});

	test('[test-id: 61803482] Cancel from move folder to trash confirmation popup leaves folder unchanged', async function (assert) {
		const destroyStub = this.sinon.stub().resolves();
		set(this, 'model', { id: 1, name: 'Test Folder', destroyRecord: destroyStub });

		await renderComponent.call(this);
		await settled();

		assert.dom(SELECTORS.modal).exists('Folder modal is rendered');
		await click(SELECTORS.cancelBtn);

		assert.notOk(destroyStub.called, 'destroyRecord was NOT called when cancel is clicked');
		assert.notOk(this.afterTrash.called, 'afterTrash was NOT called when cancel is clicked');
	});
});
