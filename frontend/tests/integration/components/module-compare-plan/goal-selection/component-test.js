import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { click ,render,triggerEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubRouter } from 'freshservice/tests/lib/stub-router';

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
		<ModuleComparePlan::GoalSelection />`
	);
}

module('Integration | Component | module-compare-plan/goal-selection', function(hooks) {
  setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubRouter();
	});

  test('it renders', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		 // Act
		await renderComponent();

     // Assert

		 assert.dom('.expore-head').exists('')
		 .hasTagName('h4')
		 .hasText(this.intl.t("thp_plan.explore_head"));

  });

  test('only first goal is selected by default', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		 // Act
		await renderComponent();

		let goals = this.element.querySelectorAll('.explore-item');

		// Assert
		 assert.dom(goals[0]).exists('first goal exists')
		 .hasClass('selected', "first goal is selected by default");

		 assert.dom(goals[1]).exists('second goal exists')
		 .doesNotHaveClass('selected', "second goal is not selected by default");

  });

  test('only first goal is disabled', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		 // Act
		await renderComponent();

		let goals = this.element.querySelectorAll('.explore-item');

		// Assert
		 assert.dom(goals[0]).exists('first goal exists')
		 .hasClass('default', "first goal is disabled");

		 assert.dom(goals[1]).exists('second goal exists')
		 .doesNotHaveClass('default', "second goal is not disabled");
  });

  test('unselected goal is selected on clicking', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		// Act
		await renderComponent();

		let goals = this.element.querySelectorAll('.explore-item');

     // Assert
		 assert.dom(goals[1]).doesNotHaveClass('selected', "currently goal is unselected");

		  // Act
		 await click(goals[1]);

		 // Assert
		 assert.dom(goals[1]).hasClass('selected', "unselected goal is selected on clicking");
  });
  test('selected goal is unselected on clicking', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		// Act
		await renderComponent();

		let goals = this.element.querySelectorAll('.explore-item')

		 // Assert
		 assert.dom(goals[1]).hasClass('selected', "currently goal is selected");

		 // Act
		await click(goals[1]);

		// Assert
		assert.dom(goals[1]).doesNotHaveClass('selected', "unselected goal is unselected on clicking");
  });

  test('background images are changing on hovering goals', async function(assert) {

		stubCurrentAccount(TEST_ACCOUNT);
		// Act
		await renderComponent();

		let goals = this.element.querySelectorAll('.explore-item')
	  let lastIndex = this.element.querySelectorAll('.explore-item').length - 1

		// Act
		await triggerEvent(goals[lastIndex], 'mouseover');

		// Assert
		assert.dom('.goal-image').exists()
		.hasClass('optimize_it_operations');
		await click('[data-test-go-to="plan-comparison-page"]');
  });
});
