import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { click , render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { clickTrigger } from 'ember-power-select/test-support/helpers';
import { selectChoose } from 'ember-power-select/test-support';

const TEST_ACCOUNT = {
	 subscription:{
		 subscription_plan: 'Starter'
		},
		isThpEnabled: true
};

async function renderComponent() {
	await render(hbs `
		<div id="default-header-wrapper"></div>
		<div id="custom-header-wrapper"></div>
		<ModuleComparePlan::PlanComparison />`
	);
}

module('Integration | Component | module-compare-plan/plan-comparison', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it renders', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		 // Act
		await renderComponent();
		let goalsTitle = this.element.querySelectorAll('.goals-filter .goal-title');

		// Assert
		assert.dom(goalsTitle[0]).exists('first goal exists')
		.hasTagName('span')
		.hasText(this.intl.t("thp_plan.goal.improve_customer_experience"));

		// Assert
		assert.dom(goalsTitle[1]).exists('second goal exists')
		.hasTagName('span')
		.hasText(this.intl.t("thp_plan.goal.it_productivity"));

		// Assert
		assert.dom(goalsTitle[2]).exists('third goal exists')
		.hasTagName('span')
		.hasText(this.intl.t("thp_plan.goal.manage_asset_lifecycle"));

  });

  test('first goal will be selected by default', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		 // Act
		await renderComponent();
		let goals = this.element.querySelectorAll('.feature-goal');

		// Assert
		assert.dom(goals[0]).exists('first goal exists')
		.hasClass('is-active', "first goal is selected by default");

  });

  test('unselected goal is selected on clicking', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		// Act
    await renderComponent();
		let goals = this.element.querySelectorAll('.feature-goal');

     // Assert
		 assert.dom(goals[1]).doesNotHaveClass('is-active', "currently goal is unselected");

		  // Act
		 await click(goals[1]);

		 // Assert
		 assert.dom(goals[1]).hasClass('is-active', "unselected goal is selected on clicking");

		  // Act
		 await click(goals[1]);
  });

	test('Next higher of user plan is selected by default in dropdown', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		// Act
    await renderComponent();

		// Assert
		assert.dom(".plan-select").exists('selected plan is Growth by default for starter in dropdown')
		.hasText(this.intl.t("thp_plan.compare_plans.growth"));

  });
	test('we can select higher plan in dropdown', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		// Act
    await renderComponent();

		// Assert
		assert.dom(".plan-select").exists('third goal exists')
		.hasText(this.intl.t("thp_plan.compare_plans.growth"));

		// Act
		await clickTrigger();

		// Act
		await selectChoose('.plan-select',this.intl.t("thp_plan.compare_plans.pro"));

		// Assert
		assert.dom(".plan-select")
		.hasText(this.intl.t("thp_plan.compare_plans.pro"));

  });

	test('if no feature is there for selected goal in try higher plan we show some messages', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		// Act
    await renderComponent();

		let goals = this.element.querySelectorAll('.goals-filter .feature-goal');

		// Assert
		assert.dom(goals[0])
		.hasText(this.intl.t("thp_plan.goal.improve_customer_experience"))
		.hasClass('is-active', "Improve Customer Experience goal is selected");

		// Assert
		assert.dom(goals[1])
		.hasText(this.intl.t("thp_plan.goal.it_productivity"))
		.doesNotHaveClass('is-active', "Increase IT Productivity goal is not selected");

		// Assert
		assert.dom(goals[2])
		.hasText(this.intl.t("thp_plan.goal.manage_asset_lifecycle"))
		.doesNotHaveClass('is-active', "Manage Asset Lifecycle goal is not selected");

		// Assert
		assert.dom('[data-test-empty="higher-plan"]')
		.doesNotExist('empty-feature box is not shown if selected goal has features for higher plan')

		// Act
		await clickTrigger('.plan-select')

		// Act
		await selectChoose('.plan-select',this.intl.t("thp_plan.compare_plans.pro"));

		// Assert
		assert.dom(".plan-select")
		.hasText(this.intl.t("thp_plan.compare_plans.pro"));

		// Assert
		assert.dom('[data-test-empty="higher-plan"]')
		.exists('empty-feature box is shown if on switching higher plan selected goal has no features for higher plan')
		// Act
		await clickTrigger('.plan-select');

		// Act
		await selectChoose('.plan-select',this.intl.t("thp_plan.compare_plans.enterprise"));

		// Assert
		assert.dom('[data-test-empty="higher-plan"]')
		.doesNotExist('empty-feature box is not shown if on switching higher plan selected goal has features for higher plan')


		// Act
		await click(goals[0]);

		// Act
		await click(goals[2]);

		// Assert
		assert.dom('[data-test-empty="higher-plan"]')
		.exists('empty-feature box is shown if goal is selected by clicking and has no features for higher plan')

			// Act
			await click(goals[0]);

			// Act
			await click(goals[2]);
  });

	test('on clicking features popup is opened', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		// Act
    await renderComponent();

		// Act
		await click('.explore-higher-plan .goal-feature');
		assert.dom(".explore-higher-plan .goal-feature").exists('feature exist')
		assert.dom(".feature-details .feature-title").exists('feature popup opens on clicking feature')
  });

});
