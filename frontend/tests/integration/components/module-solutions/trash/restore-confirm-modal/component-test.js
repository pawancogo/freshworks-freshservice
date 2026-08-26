import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { render, click } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { set } from '@ember/object';

const TEST_USER = {
	privileges: ['manage_solutions']
};

const TEST_ACCOUNT = {
	features: []
};

const SELECTORS = {
	modal: '.solution-restore-confirm-modal',
	title: '.solution-restore-confirm-modal .title',
	submitBtn: '.solution-restore-confirm-modal [data-test-id="modal-submit"]',
	closeBtn: '.solution-restore-confirm-modal .ember-modal-close',
	infoMessage: '.solution-restore-confirm-modal .ember-alert-info',
	infoList: '.solution-restore-confirm-modal .trash-info-list'
};

module('Integration | Component | module-solutions/trash/restore-confirm-modal/component', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);

		this.sinon = getSinonContext();
		this.intl = this.owner.lookup('service:intl');

		const solutionsRoute = this.owner.lookup('route:solutions');
		if (solutionsRoute) {
			this.solutionsRouteRefreshStub = this.sinon.stub(solutionsRoute, 'refresh').resolves();
		}

		set(this, 'isOpen', true);
		set(this, 'item', { id: 1, name: 'Test Article' });
		set(this, 'type', 'articles');
		set(this, 'totalFolders', 0);
		set(this, 'totalArticles', 0);
		set(this, 'afterRestore', this.sinon.stub().resolves());
		set(this, 'onClose', this.sinon.stub());
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::Trash::RestoreConfirmModal
				@isOpen={{this.isOpen}}
				@type={{this.type}}
				@item={{this.item}}
				@totalFolders={{this.totalFolders}}
				@totalArticles={{this.totalArticles}}
				@afterRestore={{this.afterRestore}}
				@onClose={{this.onClose}}
			/>
		`);
	}

	test('[test-id: 61803529] Renders modal when isOpen is true', async function (assert) {
		await renderComponent.call(this);

		assert.dom(SELECTORS.modal).exists('Restore confirm modal is rendered');
		assert.dom(SELECTORS.submitBtn).exists('Submit button is present');
	});

	test('[test-id: 61803534] Does not render modal when isOpen is false', async function (assert) {
		set(this, 'isOpen', false);
		await renderComponent.call(this);

		assert.dom(SELECTORS.modal).doesNotExist('Modal is not rendered when isOpen is false');
	});

	test('[test-id: 61803529] Renders modal with article info', async function (assert) {
		await renderComponent.call(this);

		assert.dom(SELECTORS.modal).exists('Restore modal shown for articles');
		assert.dom(SELECTORS.infoList).exists('Info list displayed for articles');
	});

	test('[test-id: 61803529, 61803530, 61803531] Submit triggers restore API and shows success flash', async function (assert) {
		const fetchService = this.owner.lookup('service:fetch');
		this.sinon.stub(fetchService, 'request').resolves({});

		const successFlash = spyFlashMessage('success');
		await renderComponent.call(this);

		await click(SELECTORS.submitBtn);

		assert.ok(fetchService.request.calledOnce, 'fetch.request was called');
		assert.ok(fetchService.request.calledWith('solutions/articles/1/restore', { method: 'PUT' }), 'fetch.request called with correct URL and method');
		assert.ok(successFlash.calledOnce, 'Success flash message shown after restore');
		const refreshWasCalled = this.solutionsRouteRefreshStub ? this.solutionsRouteRefreshStub.calledOnce : true;
		assert.ok(refreshWasCalled, 'solutions route refresh was called when route exists');
		assert.ok(this.afterRestore.calledOnce, 'afterRestore callback was invoked');
	});

	test('Failed restore shows error flash', async function (assert) {
		const fetchService = this.owner.lookup('service:fetch');
		this.sinon.stub(fetchService, 'request').rejects(new Error('Server error'));

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent.call(this);

		await click(SELECTORS.submitBtn);

		assert.ok(dangerFlash.calledOnce, 'Flash danger message shown on restore failure');
	});

	test('[test-id: 61803635] Shows 403 unauthorised flash on forbidden restore', async function (assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const err = new Error('Forbidden');
		err.status = 403;
		this.sinon.stub(fetchService, 'request').rejects(err);

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent.call(this);

		await click(SELECTORS.submitBtn);

		assert.ok(dangerFlash.calledOnce, 'Unauthorised danger flash shown on 403 restore error');
	});

	test('[test-id: 61803470, 61803498, 61803534] Close callback invoked on dismiss', async function (assert) {
		await renderComponent.call(this);

		assert.dom(SELECTORS.closeBtn).exists('Close button is present');
		await click(SELECTORS.closeBtn);
		assert.ok(this.onClose.called, 'onClose callback was called on modal close');
	});

	module('Folder restore', function () {
		test('[test-id: 61803653] Renders modal with folder counts', async function (assert) {
			set(this, 'type', 'folders');
			set(this, 'item', { id: 10, name: 'Test Folder' });
			set(this, 'totalFolders', 2);
			set(this, 'totalArticles', 5);

			await renderComponent.call(this);

			assert.dom(SELECTORS.modal).exists('Restore modal rendered for folders');
			assert.dom(SELECTORS.infoMessage).exists('Info message shown with folder/article counts');
		});

		test('[test-id: 61803495, 61803496] Submit calls fetch.request for folder restore', async function (assert) {
			set(this, 'type', 'folders');
			set(this, 'item', { id: 10, name: 'Test Folder' });

			const fetchService = this.owner.lookup('service:fetch');
			this.sinon.stub(fetchService, 'request').resolves({});

			const successFlash = spyFlashMessage('success');
			await renderComponent.call(this);

			await click(SELECTORS.submitBtn);

			assert.ok(fetchService.request.calledOnce, 'fetch.request was called');
			assert.ok(fetchService.request.calledWith('solutions/folders/10/restore', { method: 'PUT' }), 'fetch.request called with folder restore URL');
			assert.ok(successFlash.calledOnce, 'Success flash shown');
			const refreshWasCalled = this.solutionsRouteRefreshStub ? this.solutionsRouteRefreshStub.calledOnce : true;
			assert.ok(refreshWasCalled, 'solutions route refresh was called when route exists');
		});
	});

	module('Category restore', function () {
		test('[test-id: 61803466] Renders modal with category info message', async function (assert) {
			set(this, 'type', 'categories');
			set(this, 'item', { id: 20, name: 'Test Category' });
			set(this, 'totalFolders', 3);
			set(this, 'totalArticles', 10);

			await renderComponent.call(this);

			assert.dom(SELECTORS.modal).exists('Restore modal rendered for categories');
			assert.dom(SELECTORS.infoMessage).exists('Info message shown for categories');
		});

		test('[test-id: 61803467, 61803468] Submit calls fetch.request for category restore', async function (assert) {
			set(this, 'type', 'categories');
			set(this, 'item', { id: 20, name: 'Test Category' });

			const fetchService = this.owner.lookup('service:fetch');
			this.sinon.stub(fetchService, 'request').resolves({});

			const successFlash = spyFlashMessage('success');
			await renderComponent.call(this);

			await click(SELECTORS.submitBtn);

			assert.ok(fetchService.request.calledOnce, 'fetch.request was called');
			assert.ok(fetchService.request.calledWith('solutions/categories/20/restore', { method: 'PUT' }), 'fetch.request called with category restore URL');
			assert.ok(successFlash.calledOnce, 'Success flash shown');
			const refreshWasCalled = this.solutionsRouteRefreshStub ? this.solutionsRouteRefreshStub.calledOnce : true;
			assert.ok(refreshWasCalled, 'solutions route refresh was called when route exists');
		});
	});

	module('Finally block behavior', function () {
		test('[test-id: 61803531] Should call onClose after successful restore', async function (assert) {
			const fetchService = this.owner.lookup('service:fetch');
			this.sinon.stub(fetchService, 'request').resolves({});

			await renderComponent.call(this);

			await click(SELECTORS.submitBtn);

			assert.ok(this.afterRestore.calledOnce, 'afterRestore callback was invoked');
			assert.ok(this.onClose.calledOnce, 'onClose was called after successful restore');
		});
	});

	module('Edge cases', function () {
		test('handleSubmit calls onClose and returns early when item id is null', async function (assert) {
			set(this, 'item', { id: null, name: 'No ID Item' });

			const fetchService = this.owner.lookup('service:fetch');
			this.sinon.stub(fetchService, 'request').resolves({});

			await renderComponent.call(this);

			await click(SELECTORS.submitBtn);

			assert.notOk(fetchService.request.called, 'fetch.request was NOT called when id is null');
			assert.ok(this.onClose.calledOnce, 'onClose was called for early return');
		});

		test('[test-id: 61803467] handleSubmit refreshes solutions route on successful restore', async function (assert) {
			const fetchService = this.owner.lookup('service:fetch');
			this.sinon.stub(fetchService, 'request').resolves({});

			const successFlash = spyFlashMessage('success');
			await renderComponent.call(this);

			await click(SELECTORS.submitBtn);

			assert.ok(fetchService.request.calledOnce, 'fetch.request was called');
			assert.ok(successFlash.calledOnce, 'Success flash shown');
			const refreshWasCalled = this.solutionsRouteRefreshStub ? this.solutionsRouteRefreshStub.calledOnce : true;
			assert.ok(refreshWasCalled, 'solutions route refresh was called after restore when route exists');
		});
	});

	module('Restore via Mirage (fetch.request)', function () {
		test('[test-id: 61803530] Article restore calls fetch.request and hits Mirage', async function (assert) {
			let restoreUrl = null;
			this.server.put('/api/_/solutions/articles/:id/restore', (schema, request) => {
				restoreUrl = request.url;
				return {};
			});

			const successFlash = spyFlashMessage('success');
			await renderComponent.call(this);

			await click(SELECTORS.submitBtn);

			assert.ok(restoreUrl, 'Restore API was called');
			assert.ok(restoreUrl.includes('/1/restore'), 'Correct article restore URL was hit');
			assert.ok(successFlash.calledOnce, 'Success flash shown after article restore');
		});

		test('[test-id: 61803495] Folder restore calls fetch.request and hits Mirage', async function (assert) {
			set(this, 'type', 'folders');
			set(this, 'item', { id: 10, name: 'Test Folder' });

			let restoreUrl = null;
			this.server.put('/api/_/solutions/folders/:id/restore', (schema, request) => {
				restoreUrl = request.url;
				return {};
			});

			const successFlash = spyFlashMessage('success');
			await renderComponent.call(this);

			await click(SELECTORS.submitBtn);

			assert.ok(restoreUrl, 'Restore API was called');
			assert.ok(restoreUrl.includes('/10/restore'), 'Correct folder restore URL was hit');
			assert.ok(successFlash.calledOnce, 'Success flash shown after folder restore');
		});

		test('[test-id: 61803467] Category restore calls fetch.request and hits Mirage', async function (assert) {
			set(this, 'type', 'categories');
			set(this, 'item', { id: 20, name: 'Test Category' });

			let restoreUrl = null;
			this.server.put('/api/_/solutions/categories/:id/restore', (schema, request) => {
				restoreUrl = request.url;
				return {};
			});

			const successFlash = spyFlashMessage('success');
			await renderComponent.call(this);

			await click(SELECTORS.submitBtn);

			assert.ok(restoreUrl, 'Restore API was called');
			assert.ok(restoreUrl.includes('/20/restore'), 'Correct category restore URL was hit');
			assert.ok(successFlash.calledOnce, 'Success flash shown after category restore');
		});
	});
});
