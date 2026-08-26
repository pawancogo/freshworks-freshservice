import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, find } from '@ember/test-helpers';
import { selectChoose } from 'ember-power-select/test-support';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

const TEST_ACCOUNT = {
		subscription:{
				subscription_plan: 'Starter',
				trial_subscription_active: 1,
				trial_subscription_plan: 13
		},
		isThpEnabled: true
};

module('Integration | Component | module-compare-plan/plan-comparison', function(hooks) {
		setupRenderingTest(hooks);
		setupTranslations(hooks);

		test('Clicking on "Cancel Trial" button', async function(assert) {
				stubCurrentAccount(TEST_ACCOUNT);
				await render(hbs`<ModuleComparePlan::PlanComparison/>`);

				assert.dom('.cancel-activated-trial-overlay').doesNotExist("Cancel Trial dialog box is not open");

				await clickTrigger();

				await selectChoose('.plan-select',this.intl.t("thp_plan.compare_plans.pro"));

				await click(find('[data-test-id="cancel-trial-button"]'));

				assert.dom('.cancel-activated-trial-overlay').exists("After clicking 'Cancel Trial' button, dialog box is open now");
		});

		test('Cancelling trial and disabling the "Start 21-day trial" button', async function(assert) {
				stubCurrentAccount(TEST_ACCOUNT);
				await render(hbs`<ModuleComparePlan::PlanComparison/>`);

				await clickTrigger();

				await selectChoose('.plan-select',this.intl.t("thp_plan.compare_plans.pro"));

				await click(find('[data-test-id="cancel-trial-button"]'));

				assert.dom('.cancel-activated-trial-overlay').exists("Opening 'Cancel Trial' dialog box");

				await click(find('[data-test-id="terminate-trial-btn"]'));

				assert.dom('.cancel-activated-trial-overlay').doesNotExist("After Cancelling Trial, dialog box is closed");

				assert.dom('[data-test-id="start-trial-button"]').doesNotExist("'Start 21-day trial' button has been disabled");
		});
});
