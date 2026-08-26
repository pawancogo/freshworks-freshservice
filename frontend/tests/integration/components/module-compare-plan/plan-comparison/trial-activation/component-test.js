import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { render, click, find } from '@ember/test-helpers';
import { selectChoose } from 'ember-power-select/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupWindowMock } from 'ember-window-mock';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

const TEST_ACCOUNT = {
	subscription: {
		subscription_plan: 'Growth',
	},
	isThpEnabled: true,
	trial_subscription_active : null,
	trial_subscription_plan : null
};

module(
	'Integration | Component | module-compare-plan/plan-comparison',
	function (hooks) {
		setupRenderingTest(hooks);
		setupSinonSandbox(hooks);
		setupMirage(hooks);
		setupWindowMock(hooks);
		setupTranslations(hooks, {
			thp_plan: {
				compare_plans: {
					pro: 'Pro',
				},
			},
		});

		test('Clicking and Opening "Start 21-day free trial" dialog box', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			await render(hbs`<ModuleComparePlan::PlanComparison/>`);

			assert
				.dom('.activate-trial-overlay')
				.doesNotExist('Activate Trial dialog box is not open');

			await click(find('[data-test-id="start-trial-button"]'));

			assert
				.dom('.activate-trial-overlay')
				.exists(
					"After clicking 'Start 21 day trial' button, dialog box is open now"
				);
		});

		test('Selecting checkbox and Enabling "Activate" button through PlanComparison component', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			const successFlash = spyFlashMessage('success');
			await render(hbs`
				<div id="default-header-wrapper"></div>
				<div id="custom-header-wrapper"></div>
				<ModuleComparePlan::PlanComparison> 
					<ModuleComparePlan::PlanComparison::TrialActivation
						@activateTrial={{this.activateTrial}}
						@activeTrial = {{this.activeTrial}}
						@tryActivatePlan={{t (concat "thp_plan.compare_plans." this.higherPlan.name)}}
						@selectedPlanIndex = {{this.selectedPlanIndex}}
						@clickActivateButton = {{this.clickActivateButton}}/>
				</ModuleComparePlan::PlanComparison>`
			);

			await clickTrigger();

			await selectChoose(
				'.plan-select',
				this.intl.t('thp_plan.compare_plans.pro')
			);

			await click(find('[data-test-id="start-trial-button"]'));

			assert
				.dom('[data-test-id="active-trial-btn"]')
				.doesNotExist("'Activate' button disabled as checkbox is not selected");

			await click(find('[data-test-checkbox="checkbox"]'));

			assert
				.dom('[data-test-id="active-trial-btn"]')
				.exists("After checkbox selected, 'Activate' button is enabled");

			this.server.post('/api/_/trial-subscription', () => {});
			await click(find('[data-test-id="active-trial-btn"]'));

			assert
				.dom('.activate-trial-overlay')
				.doesNotExist(
					"After clicking 'Activate' button, Trial Activated & dialog box is Closed"
				);

			assert.ok(successFlash.calledWith(this.intl.t('thp_plan.activate.toast_message', { plan: 'Pro' })), 'Trial activation toaster message shown for Pro plan activation');
		});
		test('Selecting checkbox and Enabling "Activate" button through ComparePlans component', async function (assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			const successFlash = spyFlashMessage('success');
			await render(hbs`<ModuleComparePlan::PlanComparison::ComparePlans />`);

			await click(find('[data-test-id="compare-plan-button"]'));
			await click(find('[data-test-id="activate-trial-popup"]'));
	
			assert.dom(find('.activate-trial-overlay #modal-title'))
			.exists("Activate Trail modal is open and modal-title shows plan name to be activated")
			.hasText(this.intl.t('thp_plan.activate.activate_plan', { plan: this.intl.t("thp_plan.compare_plans.pro") }));

			await click(find('[data-test-checkbox="checkbox"]'));

			assert
				.dom('[data-test-id="active-trial-btn"]')
				.exists("After checkbox selected, 'Activate' button is enabled");

			this.server.post('/api/_/trial-subscription', () => {});
			await click(find('[data-test-id="active-trial-btn"]'));

			assert
				.dom('.activate-trial-overlay')
				.doesNotExist(
					"After clicking 'Activate' button, Trial Activated & dialog box is Closed"
				);

			assert.ok(successFlash.calledWith(this.intl.t('thp_plan.activate.toast_message', { plan: 'Pro' })), 'Trial activation toaster message shown for Pro plan activation');
		});
	}
);
