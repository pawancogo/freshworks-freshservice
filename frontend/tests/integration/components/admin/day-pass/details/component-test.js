import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const DAY_PASSES_MOCK = {
	day_pass_config: {
		id: 1,
		account_id: 1,
		available_passes: 3,
		auto_recharge: true,
		recharge_quantity: 25,
		created_at: '2024-09-19T17:38:30+05:30',
		updated_at: '2024-09-26T14:02:45+05:30',
	},
	success: true,
	day_pass_amounts: [
		[5, 90],
		[10, 180],
		[25, 450],
		[50, 900],
	],
};

module('Integration | Component | Admin | Day Pass | Details', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser();
		stubCurrentAccount({
			isSuspended() {
				return false;
			},
			isActive() {
				return true;
			},
			subscription: {
				has_credit_card: true, 
				not_editable_plan: false,
				currency_symbol: '$'
			}
		});
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render day pass details', async function (assert) {
		this.server.get('/api/_/admin/day-passes', DAY_PASSES_MOCK);
		
		await render(hbs`<Admin::DayPass::Tabs />`);
		assert.dom(
			'[data-test-id="available-day-pass-count"]'
		).hasText(`${DAY_PASSES_MOCK.day_pass_config.available_passes}`, 'available passes count is shown');


		assert.dom('.auto-recharge-toggle input[type="checkbox"]:checked').exists('Auto recharge toggle is checked');
	});

	test('Should render day pass details - on error', async function (assert) {
		let failureFlash = spyFlashMessage('danger');
		await render(hbs`<Admin::DayPass::Tabs />`);
		assert.ok(failureFlash.called);
	});

	test('Auto recharge section is visible + update auto recharge success', async function (assert) {
		this.server.get('/api/_/admin/day-passes', DAY_PASSES_MOCK);
		this.server.post('/api/_/admin/day-passes', DAY_PASSES_MOCK);
		await render(hbs`<Admin::DayPass::Tabs />`);
		assert.dom('.auto-recharge-toggle input[type="checkbox"]:checked').exists('Auto recharge toggle is checked')
		assert.dom('[data-test-id="auto-recharge-section"]').exists('Auto recharge section is visible');
		assert.dom('[data-test-id="auto-recharge-quatity"]').hasText(this.intl.t('fs.day_pass_management.day_pass_recharge_pack', {quantity : DAY_PASSES_MOCK.day_pass_config.recharge_quantity}));
		assert.dom('[data-test-field-name="dayPassAutoRechargeAmount"]').doesNotExist();
		await click('[data-test-id="auto-recharge-edit-btn"]');
		assert.dom('[data-test-field-name="dayPassAutoRechargeAmount"]').exists();
		assert.dom(
			'[data-test-field-name="dayPassAutoRechargeAmount"] .ember-power-select-selected-item'
		).hasText(`${DAY_PASSES_MOCK.day_pass_config.recharge_quantity} ${this.intl.t('fs.day_pass_management.day_passes')}`, 'dropdown is selected with default value');

		await click('[data-test-id="cancel-auto-recharge"]');
		await click('[data-test-id="auto-recharge-edit-btn"]');

		await click('[data-test-id="auto-recharge-submit"]');
		assert.dom('[data-test-field-name="dayPassAutoRechargeAmount"]').doesNotExist('input is hidden after submit');
	});

	test('update auto recharge failure', async function (assert) {
		this.server.get('/api/_/admin/day-passes', DAY_PASSES_MOCK);
		let failureFlash = spyFlashMessage('danger');
		await render(hbs`<Admin::DayPass::Tabs />`);
		assert.dom('.auto-recharge-toggle input[type="checkbox"]:checked').exists('Auto recharge toggle is checked')
		assert.dom('[data-test-id="auto-recharge-section"]').exists('Auto recharge section is visible');
		await click('[data-test-id="auto-recharge-edit-btn"]');
		assert.dom('[data-test-field-name="dayPassAutoRechargeAmount"]').exists();

		await click('[data-test-id="auto-recharge-submit"]');
		assert.ok(failureFlash.called);
	});

	test('Auto recharge section toggle - success', async function (assert) {
		this.server.get('/api/_/admin/day-passes', DAY_PASSES_MOCK);
		this.server.put('/api/_/admin/day-passes/toggle-auto-recharge', DAY_PASSES_MOCK);
		let successFlash = spyFlashMessage('success');
		await render(hbs`<Admin::DayPass::Tabs />`);
		assert.dom('.auto-recharge-toggle input[type="checkbox"]:checked').exists('Auto recharge toggle is checked')
		await click('.auto-recharge-toggle input[type="checkbox"]');
		assert.ok(successFlash.called);
	});

	test('Auto recharge section toggle - failure', async function (assert) {
		this.server.get('/api/_/admin/day-passes', DAY_PASSES_MOCK);
		let failureFlash = spyFlashMessage('danger');
		await render(hbs`<Admin::DayPass::Tabs />`);
		assert.dom('.auto-recharge-toggle input[type="checkbox"]:checked').exists('Auto recharge toggle is checked')
		await click('.auto-recharge-toggle input[type="checkbox"]');
		assert.ok(failureFlash.called);
	});

	test('Buy day passes', async function (assert) {
		this.server.put('/api/_/admin/day-passes/buy-now', DAY_PASSES_MOCK);
		this.server.get('/api/_/admin/day-passes', DAY_PASSES_MOCK);
		const selectedAmount = DAY_PASSES_MOCK.day_pass_amounts[0];
		let failureFlash = spyFlashMessage('danger');
		await render(hbs`<Admin::DayPass::Tabs />`);
		assert.dom(
			'[data-test-field-name="dayPassAmount"] .ember-power-select-selected-item'
		).hasText(this.intl.t('fs.day_pass_management.day_pass_pack',  { quantity: selectedAmount[0], amount: selectedAmount[1], currency: '$' }), 'dropdown is selected with default value');
		await click('[data-test-id="buy-day-pass-btn"]');
		assert.dom('[data-test-id="buy-now-consent-modal"]').exists('buy now confirmation modal is opened');
		await click('[data-test-id="modal-cancel"]');
		await click('[data-test-id="buy-day-pass-btn"]');
		await click('[data-test-id="modal-submit"]');
		assert.ok(failureFlash.called);
	});

});
