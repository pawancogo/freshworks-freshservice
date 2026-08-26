import { module, test } from 'qunit';
import { set} from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { click , render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";


module('Integration | Component | module-compare-plan/plan-comparison/goals', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

  test('it renders', async function(assert) {
		this.set('planGoal',[
			{name:"improve_customer_experience", selected:true,  features:[ 'know_management' , 'csat_survey' ] , class : 'default'},
			{name:"it_productivity" , selected:false, features:[ 'workflow_automation', 'canned_responses', 'analytics_basic' ]},
			{name:"optimize_it_operations" ,selected:false, features:[ 'acl_basic', 'default_sla', 'default_business' ]}
		]);

		this.set('chooseGoals', function(goal){
			set(goal, 'selected', !goal.selected);
		})

		// Act
    await render(hbs`<ModuleComparePlan::PlanComparison::Goals @planGoal={{this.planGoal}} @chooseGoals={{this.chooseGoals}}/>`);
		let goals = this.element.querySelectorAll('.feature-goal');

		// Assert
		assert.dom(goals[0]).exists('first goal exists')
		.hasTagName('button')
		.hasText(this.intl.t("thp_plan.goal.improve_customer_experience"));

		// Assert
		assert.dom(goals[1]).exists('second goal exists')
		.hasTagName('button')
		.hasText(this.intl.t("thp_plan.goal.it_productivity"));

		// Assert
		assert.dom(goals[2]).exists('third goal exists')
		.hasTagName('button')
		.hasText(this.intl.t("thp_plan.goal.optimize_it_operations"));

		// Act
		await click(goals[1]);

		// Assert
		assert.dom(goals[1]).hasClass('is-active', "unselected goal is selected on clicking");

		// Act
		await click(goals[1]);

		// Assert
		assert.dom(goals[1]).doesNotHaveClass('is-active', "currently goal is unselected");
  });
});
