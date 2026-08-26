import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, find } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupTranslations } from "freshservice/tests/lib/intl";

const TEST_ACCOUNT = {
	subscription:{
		subscription_plan: 'Starter'
	},
	isThpEnabled: true
};
const TEST_ACCOUNT_TRAIL_ACTIVE = {
	subscription:{
		subscription_plan: 'Growth',
		trial_subscription_active : 1,
		trial_subscription_plan : 13
	},
	isThpEnabled: true
};
const TEST_ACCOUNT_NOT_TRAIL_ACTIVE = {
	subscription:{
		subscription_plan: 'Growth',
		trial_subscription_active : null,
		trial_subscription_plan : null
	},
	isThpEnabled: true
};

module('Integration | Component | module-compare-plan/plan-comparison/compare-plans', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('Clicking and Opening Compare plans dialog box', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<ModuleComparePlan::PlanComparison::ComparePlans />`);

		assert.dom('.compare-plans').doesNotExist("Compare plans dialog box is NOT open");

		await click(find('[data-test-id="compare-plan-button"]'));

		assert.dom('.compare-plans').exists("After clicking Compare plans button, dialog box is open now");
  });

	test('Selecting a specific goal', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		await render(hbs`<ModuleComparePlan::PlanComparison::ComparePlans />`);

		await click(find('[data-test-id="compare-plan-button"]'));

		assert.dom('[data-test-filteroption="improve_customer_experience"]').doesNotHaveClass('is-active', "All filters are unselected");
		assert.dom('[data-test-category="it_productivity"]').exists("'IT productivity features' are also visible");

		await click(find('[data-test-filteroption="improve_customer_experience"]'));

		assert.dom('[data-test-filteroption="improve_customer_experience"]').hasClass('is-active', "'Improve customer experience' filter is selected on clicking");
		assert.dom('[data-test-category="it_productivity"]').doesNotExist("'IT productivity' features are NO longer visible");
	});
	test('Text is shown in Popup with activated plan name when trial is activated', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT_TRAIL_ACTIVE);
		await render(hbs`<ModuleComparePlan::PlanComparison::ComparePlans />`);

		await click(find('[data-test-id="compare-plan-button"]'));

		assert.dom('[data-test-id="trial-plan-text"]')
		.exists("Active Trail text is shown")
		.hasText(this.intl.t('thp_plan.compare_plans.after_trial_activated', { plan: this.intl.t("thp_plan.compare_plans.pro") }));
	});
	test('Text is shown in Popup with plan name to be activated when trial is not activated', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT_NOT_TRAIL_ACTIVE);
		await render(hbs`<ModuleComparePlan::PlanComparison::ComparePlans />`);

		await click(find('[data-test-id="compare-plan-button"]'));
		await click(find('[data-test-id="activate-trial-popup"]'));

		assert.dom(find('.activate-trial-overlay #modal-title'))
		.exists("Activate Trail modal is open and modal-title shows plan name to be activated")
		.hasText(this.intl.t('thp_plan.activate.activate_plan', { plan: this.intl.t("thp_plan.compare_plans.pro") }));
	});
});