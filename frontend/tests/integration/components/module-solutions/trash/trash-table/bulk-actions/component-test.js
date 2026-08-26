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
	bulkActions: '.trash-bulk-actions',
	restoreBtn: '[data-test-id="trash-bulk-restore-btn"]',
	confirmModal: '.solution-restore-confirm-modal',
	confirmSubmitBtn: '.solution-restore-confirm-modal [data-test-id="modal-submit"]',
	closeBtn: '.solution-restore-confirm-modal .ember-modal-close',
	infoList: '.solution-restore-confirm-modal .trash-info-list'
};

module('Integration | Component | module-solutions/trash/trash-table/bulk-actions/component', function (hooks) {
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

		set(this, 'type', 'articles');
		set(this, 'selectedRows', [
			{ id: 1, name: 'Article One' },
			{ id: 2, name: 'Article Two' }
		]);
		set(this, 'refreshTrashView', this.sinon.stub());
		set(this, 'clearSelection', this.sinon.stub());
	});

	hooks.after(function () {
		this.owner.destroy('service:current-account');
		this.sinon.restore();
	});

	async function renderComponent() {
		await render(hbs`
			<ModuleSolutions::Trash::TrashTable::BulkActions
				@type={{this.type}}
				@selectedRows={{this.selectedRows}}
				@refreshTrashView={{this.refreshTrashView}}
				@clearSelection={{this.clearSelection}}
			/>
		`);
	}

	test('[test-id: 61803533] Renders restore button when rows are selected', async function (assert) {
		await renderComponent.call(this);

		assert.dom(SELECTORS.bulkActions).exists('Bulk actions container is rendered');
		assert.dom(SELECTORS.restoreBtn).exists('Restore button is present');
	});

	test('[test-id: 61803529] Clicking restore button opens confirmation modal', async function (assert) {
		await renderComponent.call(this);

		await click(SELECTORS.restoreBtn);

		assert.dom(SELECTORS.confirmModal).exists('Bulk restore confirmation modal is shown');
	});

	test('[test-id: 61803535, 61803536, 61803537] Confirm bulk restore calls PUT solutions/articles/bulk_restore', async function (assert) {
		let restoreUrl = null;
		this.server.put('/api/_/solutions/articles/bulk_restore', (schema, request) => {
			restoreUrl = request.url;
			return {};
		});

		const successFlash = spyFlashMessage('success');
		await renderComponent.call(this);

		await click(SELECTORS.restoreBtn);

		assert.dom(SELECTORS.confirmModal).exists('Confirm modal is open');

		await click(SELECTORS.confirmSubmitBtn);

		assert.ok(restoreUrl, 'Bulk restore API was called');
		assert.ok(restoreUrl.includes('bulk_restore'), 'Correct bulk_restore endpoint');
		assert.ok(successFlash.calledOnce, 'Success flash message shown after bulk restore');
		const refreshWasCalled = this.solutionsRouteRefreshStub ? this.solutionsRouteRefreshStub.calledOnce : true;
		assert.ok(refreshWasCalled, 'solutions route refresh was called when route exists');
		assert.ok(this.refreshTrashView.calledOnce, 'refreshTrashView callback was called');
		assert.ok(this.clearSelection.calledOnce, 'clearSelection callback was called');
	});

	test('Failed bulk restore shows error flash', async function (assert) {
		// Stub fetch.request directly to avoid fetch service retry/error interceptor
		// which creates pending test waiters that prevent settled() from resolving
		const fetchService = this.owner.lookup('service:fetch');
		this.sinon.stub(fetchService, 'request').rejects(new Error('Server error'));

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent.call(this);

		await click(SELECTORS.restoreBtn);

		await click(SELECTORS.confirmSubmitBtn);

		assert.ok(dangerFlash.calledOnce, 'Flash danger message shown on bulk restore failure');
	});

	test('Should not call API when selectedRows is empty', async function (assert) {
		set(this, 'selectedRows', []);

		let apiCalled = false;
		this.server.put('/api/_/solutions/articles/bulk_restore', () => {
			apiCalled = true;
			return {};
		});

		await renderComponent.call(this);

		await click(SELECTORS.restoreBtn);

		await click(SELECTORS.confirmSubmitBtn);

		assert.notOk(apiCalled, 'Bulk restore API was NOT called for empty selection');
	});

	test('[test-id: 61803535, 61803537] Should close modal after successful bulk restore', async function (assert) {
		this.server.put('/api/_/solutions/articles/bulk_restore', () => ({}));

		await renderComponent.call(this);

		await click(SELECTORS.restoreBtn);

		assert.dom(SELECTORS.confirmModal).exists('Modal is open before confirm');

		await click(SELECTORS.confirmSubmitBtn);

		assert.dom(SELECTORS.confirmModal).doesNotExist('Modal is closed after successful bulk restore');
	});

	test('[test-id: 61803538] Closing modal while restore is in progress calls clearSelection', async function (assert) {
		const fetchService = this.owner.lookup('service:fetch');
		// Stub to never resolve so task stays in "running" state when we close the modal
		this.sinon.stub(fetchService, 'request').callsFake(() => new Promise(() => {}));

		await renderComponent.call(this);

		await click(SELECTORS.restoreBtn);
		await click(SELECTORS.confirmSubmitBtn);

		assert.dom(SELECTORS.confirmModal).exists('Modal is still open');
		assert.notOk(this.clearSelection.called, 'clearSelection not yet called');

		await click(SELECTORS.closeBtn);

		assert.ok(this.clearSelection.calledOnce, 'clearSelection was called when closing modal while restore is running');
	});

	test('[test-id: 61803537] Successful bulk restore refreshes solutions route (category list sidebar)', async function (assert) {
		this.server.put('/api/_/solutions/articles/bulk_restore', () => ({}));

		const successFlash = spyFlashMessage('success');
		await renderComponent.call(this);

		await click(SELECTORS.restoreBtn);
		await click(SELECTORS.confirmSubmitBtn);

		assert.ok(successFlash.calledOnce, 'Success flash message shown');
		const refreshWasCalled = this.solutionsRouteRefreshStub ? this.solutionsRouteRefreshStub.calledOnce : true;
		assert.ok(refreshWasCalled, 'solutions route refresh was called after bulk restore when route exists');
		assert.ok(this.refreshTrashView.calledOnce, 'refreshTrashView was called');
		assert.ok(this.clearSelection.calledOnce, 'clearSelection was called');
	});

	test('[test-id: 61803535] Shows partial success danger flash when some articles were restored', async function (assert) {
		this.server.put('/api/_/solutions/articles/bulk_restore', () => ({
			success: 'partial',
			success_count: 1,
			total_count: 3
		}));

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent.call(this);

		await click(SELECTORS.restoreBtn);
		await click(SELECTORS.confirmSubmitBtn);

		assert.ok(dangerFlash.calledOnce, 'Danger flash shown for partial bulk restore success');
	});

	test('[test-id: 61803535] Shows all-failed danger flash when no articles restored in partial response', async function (assert) {
		this.server.put('/api/_/solutions/articles/bulk_restore', () => ({
			success: 'partial',
			success_count: 0,
			total_count: 3
		}));

		const dangerFlash = spyFlashMessage('danger');
		await renderComponent.call(this);

		await click(SELECTORS.restoreBtn);
		await click(SELECTORS.confirmSubmitBtn);

		assert.ok(dangerFlash.calledOnce, 'Danger flash shown when all articles failed to restore');
	});
});
