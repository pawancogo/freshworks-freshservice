import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitUntil, settled } from '@ember/test-helpers';
import { triggerKeyDown } from 'ember-keyboard';
import sinon from 'sinon';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import errorResponses from 'freshservice/tests/lib/error-responses';

import AdjacentItemsPage from 'freshservice/tests/pages/components/app-components/tcpr-common/adjacent-items';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { MODULE_CONFIG } from 'freshservice/constants/changes/module-config';

import {
	adjacentItemslocalStorage,
	adjacentItemslocalStorageWithOneItem,
	adjacentItemslocalStorageWithNextPage,
	adjacentItemslocalStorageWithPrevPage,
	nextPageResp,
	prevPageResp,
	emptyPage
} from 'freshservice/mirage/constants/module-changes/adjacent-items';

import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Integration | Component | module-changes/details/quick-actions/adjacent-items', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser({
			privileges: ['edit_changes'],
			scoped_privileges: { 0: ['edit_changes'], 1: [], 2: [], 3: [] },
			preferences: { shortcuts_enabled: true }
		});

		this.store = this.owner.lookup('service:store');
		this.server.loadFixtures('changes');

		this.moduleConfig = MODULE_CONFIG;
		this.moduleName = MODULE_CONFIG.modulePlural;
		this.navigateChange = (id) => { this.router.transitionTo('changes.show', id) };
		this.prevItemKey = this.intl.t('fs.common.modules.quick_actions.adjacent_items.prev_change');
		this.nextItemKey = this.intl.t('fs.common.modules.quick_actions.adjacent_items.next_change');

		this.router = this.owner.lookup('service:router');
		this.router.set('transitionTo', () => { /*Do Nothing*/ });
		this.sinon = getSinonContext();
		this.sinon.stub(this.router, 'transitionTo');
		this.adjacentActions = AdjacentItemsPage.actions;

		this.moduleService = this.owner.lookup(`service:${this.moduleName}`);
		this.sinon = getSinonContext();
		this.sinon.stub(this.moduleService, 'adjacentItemsList');
		this.failureToastrSpy = spyFlashMessage('danger');
	});

    hooks.afterEach(function() {
		this.owner.destroy('service:store');
		this.owner.destroy('service:router');
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
		this.owner.destroy(`service:${this.moduleName}`);
	});

	let renderAdjacentItemsComponent = async () => {
		await render(hbs`
			<AppComponents::TcprCommon::AdjacentItems
				@model		= {{this.model}}
				@moduleConfig	= {{this.moduleConfig}}
				@navigateItem	= {{this.navigateChange}}
				@nextItemKey	= {{this.nextItemKey}}
				@prevItemKey	= {{this.prevItemKey}}
				@disableAdjItem	= {{false}}
			/>
		`)
	}

	// Usecase 1:
	// When navigating without LocalStorage in FE testcases starts here.

	test('Should have disabled previous and enabled next button with no localStorage', async function (assert) {
		this.model = await this.store.findRecord('change', 1, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.ok(this.adjacentActions.prevItemBtnExist, 'Adjacent prev change btn is rendered');
		assert.ok(this.adjacentActions.nextItemBtnExist, 'Adjacent next change btn is rendered');
		assert.ok(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is disabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await this.adjacentActions.clickNextItemBtn();
		await waitUntil(() => this.router.transitionTo.calledOnce, { timeout: 2000 })
		assert.ok(this.router.transitionTo.calledOnce);
	});

	test('Should have enabled previous and next button with no localStorage', async function (assert) {
		this.model = await this.store.findRecord('change', 2, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.ok(this.adjacentActions.prevItemBtnExist, 'Adjacent prev change btn is rendered');
		assert.ok(this.adjacentActions.nextItemBtnExist, 'Adjacent next change btn is rendered');
		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await this.adjacentActions.clickPrevItemBtn();
		await waitUntil(() => this.router.transitionTo.calledOnce, { timeout: 2000 })
		assert.ok(this.router.transitionTo.calledOnce);
	});

	// When navigating without LocalStorage in FE testcases ends here.

	// Usecase 2:
	// When navigating with matching LocalStorage in FE testcases starts here.

	test('Should move to previous item when its available in LocalStorage', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorage;

		this.model = await this.store.findRecord('change', 3, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await this.adjacentActions.clickPrevItemBtn();
		await waitUntil(() => this.router.transitionTo.calledOnce, { timeout: 2000 })
		assert.ok(this.router.transitionTo.calledOnce);
	});

	test('Should move to next item when its available in LocalStorage', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorage;

		this.model = await this.store.findRecord('change', 3, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await this.adjacentActions.clickNextItemBtn();
		await waitUntil(() => this.router.transitionTo.calledOnce, { timeout: 2000 })
		assert.ok(this.router.transitionTo.calledOnce);
	});

	test('Should have no prev item button when reached the first item in page 1 of localStorage', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorage;

		this.model = await this.store.findRecord('change', 1, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.ok(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is disabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');
	});

	test('Should have no next item button when reached the item in last page of localStorage', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorage;

		this.model = await this.store.findRecord('change', 4, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.ok(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is disabled');
	});

	test('Should have buttons disabled when there are no adjacent items in localStorage', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithOneItem;

		this.model = await this.store.findRecord('change', 1, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.ok(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is disabled');
		assert.ok(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is disabled');
	});

	// When navigating with matching LocalStorage in FE testcases ends here.

	// Usecase 3:
	// When navigating with adjacent_items api with not matching LocalStorage in FE testcases starts here.

	test('Should have buttons enabled with BE API response instead of localStorage', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithOneItem;

		this.model = await this.store.findRecord('change', 3, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');
	});

	test('Should handle adjacent BE API error response with proper toaster', async function (assert) {
		const EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
		const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;

		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithOneItem;

		// Mocking the api to throw error
		this.server.get('/api/_/changes/:id/get-adjacent-items', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		this.model = await this.store.findRecord('change', 3, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.ok(this.failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected failure toastr is shown');
		assert.ok(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is disabled');
		assert.ok(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is disabled');
	});

	// When navigating with adjacent_items api with not matching LocalStorage in FE testcases ends here.

	// Usecase 4:
	// When navigating from the edge of the adjacent LocalStorage list in FE testcases starts here.

	test('Should navigate to page 2 with localStorage', async function (assert) {
		stubCurrentAccount({ isMultiWorkspaceMode: true, });
		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithNextPage;

		// Mocking the filter api here.
		this.server.get('/api/_/changes', nextPageResp, 200);

		this.model = await this.store.findRecord('change', 2, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await this.adjacentActions.clickNextItemBtn();
		await waitUntil(() => this.router.transitionTo.calledOnce, { timeout: 2000 })
		assert.ok(this.router.transitionTo.calledOnce);

		assert.equal(this.moduleService.adjacentItemsList.page, 2, 'Navigated to first item in page 2 of the current filter');
	});

	test('Should navigate to page 1 with localStorage', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithPrevPage;

		// Mocking the filter api here.
		this.server.get('/api/_/changes', prevPageResp, 200);

		this.model = await this.store.findRecord('change', 3, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await this.adjacentActions.clickPrevItemBtn();
		await waitUntil(() => this.router.transitionTo.calledOnce, { timeout: 2000 })
		assert.ok(this.router.transitionTo.calledOnce);

		assert.equal(this.moduleService.adjacentItemsList.page, 1, 'Navigated to last item in page 1 of the current filter');
	});

	test('Should make hasNextPage in localStorage as false if next page items are deleted', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithNextPage;

		// Mocking the filter api here.
		this.server.get('/api/_/changes', emptyPage, 200);

		this.model = await this.store.findRecord('change', 2, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await this.adjacentActions.clickNextItemBtn();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.ok(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is disabled');
		assert.false(this.moduleService.adjacentItemsList.hasNextPage, 'Next page set to false based on current filter response');
	});

	test('Should make page in localStorage as 1 if previous page items are deleted', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithPrevPage;

		// Mocking the filter api here.
		this.server.get('/api/_/changes', emptyPage, 200);

		this.model = await this.store.findRecord('change', 3, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await this.adjacentActions.clickPrevItemBtn();

		assert.ok(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is disabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');
		assert.equal(this.moduleService.adjacentItemsList.page, 1, 'page set to 1 based on current filter response');
	});

	test('Should handle adjacent index BE API error response with proper toaster', async function (assert) {
		const EXPECTED_TOASTR_MSG = this.intl.t('fs.errors.something_went_wrong');
		const ERROR_TYPE = HTTP_STATUS_CODES.InternalServerError;

		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithPrevPage;

		// Mocking the api to throw error
		this.server.get('/api/_/changes', errorResponses[ERROR_TYPE], +ERROR_TYPE);

		this.model = await this.store.findRecord('change', 3, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		await this.adjacentActions.clickPrevItemBtn();

		assert.ok(this.failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected failure toastr is shown');
	});

	// Usecase 5:
	// Change with cab meeting usecase.

	test('Should handle change with cab meeting mode enabled', async function (assert) {
		this.model = await this.store.findRecord('change', 3, { include: 'requester,stats' });

		await render(hbs`
			<AppComponents::TcprCommon::AdjacentItems
				@model		= {{this.model}}
				@moduleConfig	= {{this.moduleConfig}}
				@navigateItem	= {{this.navigateChange}}
				@nextItemKey	= {{this.nextItemKey}}
				@prevItemKey	= {{this.prevItemKey}}
				@disableAdjItem	= {{true}}
			/>
		`)

		assert.ok(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is disabled');
		assert.ok(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is disabled');
	});

	// Keyboard shortcuts cases

	test('Should trigger shortcut for next change', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithNextPage;
		let navigatePrevPage = sinon.spy();
		let navigateNextPage = sinon.spy();

		let PcrDetailsShortcutService = this.owner.factoryFor('service:keyboard-shortcuts.pcr-details');
		PcrDetailsShortcutService = PcrDetailsShortcutService.create();
		PcrDetailsShortcutService.context = { navigatePrevPage: navigatePrevPage, navigateNextPage: navigateNextPage };

		// Mocking the filter api here.
		this.server.get('/api/_/changes', nextPageResp, 200);

		this.model = await this.store.findRecord('change', 2, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await triggerKeyDown('Alt+ArrowRight');
		await settled();
		assert.ok(navigateNextPage.calledOnce);
	});

	test('Should trigger shortcut for previous change', async function (assert) {
		this.moduleService.adjacentItemsList = adjacentItemslocalStorageWithNextPage;
		let navigatePrevPage = sinon.spy();
		let navigateNextPage = sinon.spy();

		let PcrDetailsShortcutService = this.owner.factoryFor('service:keyboard-shortcuts.pcr-details');
		PcrDetailsShortcutService = PcrDetailsShortcutService.create();
		PcrDetailsShortcutService.context = { navigatePrevPage: navigatePrevPage, navigateNextPage: navigateNextPage };

		// Mocking the filter api here.
		this.server.get('/api/_/changes', prevPageResp, 200);

		this.model = await this.store.findRecord('change', 3, { include: 'requester,stats' });

		await renderAdjacentItemsComponent();

		assert.notOk(this.adjacentActions.isPrevBtnDisabled, 'Adjacent prev change btn is enabled');
		assert.notOk(this.adjacentActions.isNextBtnDisabled, 'Adjacent next change btn is enabled');

		await triggerKeyDown('Alt+ArrowLeft');
		await settled();
		assert.ok(navigatePrevPage.calledOnce);
	});
});
