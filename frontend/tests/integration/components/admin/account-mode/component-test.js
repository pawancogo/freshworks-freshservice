import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { click, render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import window, { setupWindowMock } from 'ember-window-mock';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from "freshservice/tests/lib/spy-flash-message";
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import accountMode from 'freshservice/tests/pages/components/admin/account-mode/account-mode';

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	// // AccountModeListComponent#multiPortalEnabled reads subscription.subscription_plan
	// features: ['multiple_portals_itsm'],
	// temp_features: ['esm_multiple_portals_itsm']

};

const MSP_TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	features: ['msp_plugin'],
	// temp_features: ['esm_multiple_portals_itsm']
};

const MODAL_SELECTOR = '.switch-account-mode-modal';
const SELECT_MODE_BUTTON = '[data-test-id="am-list-container"] [data-test-id="select-btn"]';
const MODAL_SUBMIT_BUTTON = `${MODAL_SELECTOR} [data-test-id="modal-submit"]`;
const MODAL_CANCEL_BUTTON = `${MODAL_SELECTOR} [data-test-id="modal-cancel"]`;
const MODAL_BACK_BUTTON = `${MODAL_SELECTOR} [data-test-id="am-mode-switch-back-btn"]`;

async function renderComponent() {
	await render(hbs`<Admin::AccountMode::List />`);
}

async function openSwitchModeModal() {
	await click(SELECT_MODE_BUTTON);
}

module('Integration | Component | Admin | Account Mode', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupWindowMock(hooks);
	let locationReloadStub;

	hooks.beforeEach(function () {
		stubCurrentAccount(TEST_ACCOUNT);
		this.sinon = getSinonContext();
		locationReloadStub = this.sinon.stub(window.location, 'reload');
	});
	hooks.afterEach(function () {
		locationReloadStub.restore();
	});

	test('Should render the Default Employee Support Account Mode', async function (assert) {
		await render(hbs`<Admin::AccountMode::List />`);

		assert.equal(accountMode.accountModes, 2, 'Should have 2 Account Mode types');
		assert.equal(accountMode.defaultSelectedAccountMode, 1, 'By Default "Employee Support" Account Mode should be selected');
		assert.equal(accountMode.accountModeName, 't:fs.account_mode.esm.title:()', 'Selected Account Mode Name should be "Employee Support"');
		assert.ok(accountMode.amSelectedButton, '"Employee Support" Account Mode should show selected button');
		assert.notOk(accountMode.amSelectButton, '"Employee Support" Account Mode should show select button');
		await accountMode.selectDiffAccountMode();
		assert.equal(accountMode.diffAmModalTitle, 't:fs.account_mode.msp.switch_to_mode.title:()', '"Managed Services Mode" selection modal is shown');
		await accountMode.switchAmButton();
		assert.ok(locationReloadStub.calledOnce);
	});

	test('Should render the Default Managed Services Account Mode', async function (assert) {
		stubCurrentAccount(MSP_TEST_ACCOUNT);
		await render(hbs`<Admin::AccountMode::List />`);

		assert.equal(accountMode.accountModes, 2, 'Should have 2 Account Mode types');
		assert.equal(accountMode.defaultSelectedAccountMode, 1, 'By Default "Managed Services" Account Mode should be selected');
		assert.equal(accountMode.accountModeName, 't:fs.account_mode.msp.title_msp:()', 'Selected Account Mode Name should be "Managed Services"');
		assert.ok(accountMode.amSelectedButton, '"Managed Services" Account Mode should show selected button');
		assert.notOk(accountMode.amSelectButton, '"Managed Services" Account Mode should show select button');
		await accountMode.selectDiffAccountMode();
		assert.equal(accountMode.diffAmModalTitle, 't:fs.account_mode.esm.switch_to_mode.title:()', '"Employee Support Mode" selection modal is shown');
		await accountMode.switchAmButton();
		assert.ok(locationReloadStub.calledOnce);
	});

	test('Should show error flash message during Account Mode switch', async function (assert) {
		stubCurrentAccount(TEST_ACCOUNT);

		let failureToastrSpy = spyFlashMessage("danger");
		this.server.post('/itil/account_settings/enable_msp_plugin', {}, 500);

		await render(hbs`<Admin::AccountMode::List />`);

		await accountMode.selectDiffAccountMode();
		await accountMode.switchAmButton();
		assert.ok(failureToastrSpy.calledOnce);
	});

	test('it does not show success flash on ESM to MSP switch when esm_multiple_portals_itsm temp feature is disabled', async function (assert) {
		assert.expect(2);

		stubCurrentAccount(TEST_ACCOUNT);
		const successFlashSpy = spyFlashMessage('success');
		this.server.post('/itil/account_settings/enable_msp_plugin', () => new Response(204, {}, {}));

		await render(hbs`<Admin::AccountMode::List />`);
		await accountMode.selectDiffAccountMode();
		await accountMode.switchAmButton();

		assert.notOk(successFlashSpy.called, 'Success flash should not be shown without temp feature');
		assert.ok(locationReloadStub.calledOnce, 'Page should still reload on successful switch');
	});

	test('it does not show success flash on MSP to ESM switch when esm_multiple_portals_itsm temp feature is disabled', async function (assert) {
		assert.expect(2);

		stubCurrentAccount(MSP_TEST_ACCOUNT);
		const successFlashSpy = spyFlashMessage('success');
		this.server.post('/itil/account_settings/disable_msp_plugin', () => new Response(204, {}, {}));

		await render(hbs`<Admin::AccountMode::List />`);
		await accountMode.selectDiffAccountMode();
		await accountMode.switchAmButton();

		assert.notOk(successFlashSpy.called, 'Success flash should not be shown without temp feature');
		assert.ok(locationReloadStub.calledOnce, 'Page should still reload on successful switch');
	});

	test('it does not show success flash when multiple_portals_itsm is on without esm_multiple_portals_itsm temp feature', async function (assert) {
		assert.expect(2);

		stubCurrentAccount({
			...TEST_ACCOUNT,
			features: ['multiple_portals_itsm']
		});
		const successFlashSpy = spyFlashMessage('success');
		this.server.post('/itil/account_settings/enable_msp_plugin', () => new Response(204, {}, {}));

		await render(hbs`<Admin::AccountMode::List />`);
		await accountMode.selectDiffAccountMode();
		await accountMode.switchAmButton();

		assert.notOk(successFlashSpy.called, 'Success flash should depend on temp feature, not multi-portal feature alone');
		assert.ok(locationReloadStub.calledOnce, 'Page should still reload on successful switch');
	});

	module('temp flag enabled', function (nestedHooks) {
		nestedHooks.beforeEach(function () {
			stubCurrentAccount({
				...TEST_ACCOUNT,
				features: ['multiple_portals_itsm'],
				temp_features: ['esm_multiple_portals_itsm']
			});
		});

		test('it renders validator content and uses flag-enabled submit copy', async function (assert) {
			assert.expect(4);

			await renderComponent();
			await openSwitchModeModal();

			assert.dom('[data-test-id="am-validator-container"]').exists('Validator content should be shown');
			assert.dom('[data-test-id="am-validator-msp-prevalidation"]').exists('MSP pre-validation section should be shown');
			assert.dom('[data-test-id="am-legacy-description"]').doesNotExist('Legacy description should not be shown');
			assert.dom(MODAL_SUBMIT_BUTTON).hasText('t:fs.account_mode.mode_switch_impacts.switch_now_btn:()', 'Submit button should use flag-enabled copy');
		});

		test('it validates before switch and proceeds when validation is valid', async function (assert) {
			assert.expect(4);

			let validateEndpointHit = false;

			this.server.get('/itil/account_settings/mode_switch_details', () => {
				validateEndpointHit = true;
				assert.ok(true, 'Validation endpoint should be hit');
				return {
					valid: true,
					portals_to_review: [],
					solution_categories_to_review: []
				};
			});
			this.server.post('/itil/account_settings/enable_msp_plugin', () => {
				assert.ok(true, 'Enable endpoint should be hit');
				assert.ok(validateEndpointHit, 'Validation endpoint should be hit before enable endpoint');
				return new Response(204, {}, {});
			});

			await renderComponent();
			await openSwitchModeModal();
			await click(MODAL_SUBMIT_BUTTON);

			assert.ok(locationReloadStub.calledOnce, 'Page should reload on successful switch');
		});

		test('it shows success flash with message when mode switch succeeds', async function (assert) {
			assert.expect(1);

			const successFlashSpy = spyFlashMessage('success');

			this.server.get('/itil/account_settings/mode_switch_details', () => ({
				valid: true,
				portals_to_review: [],
				solution_categories_to_review: []
			}));
			this.server.post('/itil/account_settings/enable_msp_plugin', () => new Response(204, {}, {}));

			await renderComponent();
			await openSwitchModeModal();
			await click(MODAL_SUBMIT_BUTTON);

			assert.ok(successFlashSpy.calledOnce, 'Success flash should be shown after switch');
		});

		test('it blocks switch and shows issues state when validation is invalid', async function (assert) {
			assert.expect(6);

			this.server.get('/itil/account_settings/mode_switch_details', () => {
				assert.ok(true, 'Validation endpoint should be hit');
				return {
					valid: false,
					portals_to_review: [{ id: 1, name: 'Portal A' }],
					solution_categories_to_review: [{ id: 1, name: 'Category A' }]
				};
			});
			this.server.post('/itil/account_settings/enable_msp_plugin', () => {
				assert.ok(false, 'Enable endpoint should not be hit');
				return new Response(204, {}, {});
			});

			await renderComponent();
			await openSwitchModeModal();
			await click(MODAL_SUBMIT_BUTTON);

			assert.dom('[data-test-id="am-validator-issues-state"]').exists('Issues state should be shown');
			assert.dom(MODAL_BACK_BUTTON).exists('Back button should be shown in issues state');
			assert.dom('[data-test-id="am-issues-portals-section"]').exists('Portal issues section should be shown');
			assert.dom('[data-test-id="am-issues-categories-section"]').exists('Category issues section should be shown');
			assert.dom(MODAL_SUBMIT_BUTTON).hasClass('disabled', 'Submit button should have disabled class while issues are unresolved');
		});

		test('it returns to pre-validation when back is clicked from issues state', async function (assert) {
			assert.expect(3);

			this.server.get('/itil/account_settings/mode_switch_details', () => ({
				valid: false,
				portals_to_review: [{ id: 1, name: 'Portal A' }],
				solution_categories_to_review: [{ id: 1, name: 'Category A' }]
			}));

			await renderComponent();
			await openSwitchModeModal();
			await click(MODAL_SUBMIT_BUTTON);
			assert.dom('[data-test-id="am-validator-issues-state"]').exists('Issues state should be shown');

			await click(MODAL_BACK_BUTTON);
			assert.dom('[data-test-id="am-validator-msp-prevalidation"]').exists('Pre-validation content should be shown again');
			assert.dom('[data-test-id="am-validator-issues-state"]').doesNotExist('Issues state should be cleared');
		});

		test('it shows danger flash and closes modal when validation fails', async function (assert) {
			assert.expect(4);

			const failureToastrSpy = spyFlashMessage('danger');
			this.server.get('/itil/account_settings/mode_switch_details', () => {
				assert.ok(true, 'Validation endpoint should be hit');
				return {
					message: 'Validation failed'
				};
			}, 500);

			await renderComponent();
			await openSwitchModeModal();
			await click(MODAL_SUBMIT_BUTTON);

			assert.ok(failureToastrSpy.calledOnce, 'Danger flash should be shown');
			assert.ok(locationReloadStub.notCalled, 'Page should not reload on validation failure');
			assert.dom(MODAL_SELECTOR).doesNotExist('Modal should close on validation failure');
		});

		test('it skips validation for MSP to ESM switch even when temp flag is enabled', async function (assert) {
			assert.expect(4);
			let validationEndpointHit = false;

			stubCurrentAccount({
				...MSP_TEST_ACCOUNT,
				features: ['msp_plugin', 'multiple_portals_itsm'],
				temp_features: ['esm_multiple_portals_itsm']
			});
			this.server.get('/itil/account_settings/mode_switch_details', () => {
				validationEndpointHit = true;
				return {
					valid: true,
					portals_to_review: [],
					solution_categories_to_review: []
				};
			});
			this.server.post('/itil/account_settings/disable_msp_plugin', () => {
				assert.ok(true, 'Disable endpoint should be hit');
				return new Response(204, {}, {});
			});

			await renderComponent();
			await openSwitchModeModal();
			await click(MODAL_SUBMIT_BUTTON);

			assert.notOk(validationEndpointHit, 'Validation endpoint should not be hit for MSP to ESM flow');
			assert.ok(locationReloadStub.calledOnce, 'Page should reload on successful switch');
			assert.dom(MODAL_SELECTOR).doesNotExist('Modal should close after successful switch');
		});

		test('it resets state when modal is closed and reopened', async function (assert) {
			assert.expect(5);

			this.server.get('/itil/account_settings/mode_switch_details', () => {
				assert.ok(true, 'Validation endpoint should be hit');
				return {
					valid: false,
					portals_to_review: [{ id: 1, name: 'Portal A' }],
					solution_categories_to_review: [{ id: 1, name: 'Category A' }]
				};
			});

			await renderComponent();
			await openSwitchModeModal();
			await click(MODAL_SUBMIT_BUTTON);
			assert.dom('[data-test-id="am-validator-issues-state"]').exists('Issues state should be shown after invalid validation');

			await click(MODAL_CANCEL_BUTTON);
			assert.dom(MODAL_SELECTOR).doesNotExist('Modal should close on cancel');

			await openSwitchModeModal();
			assert.dom('[data-test-id="am-validator-msp-prevalidation"]').exists('Pre-validation state should be reset on reopen');
			assert.dom('[data-test-id="am-validator-issues-state"]').doesNotExist('Issues state should not persist after reopen');
		});
	});
});
