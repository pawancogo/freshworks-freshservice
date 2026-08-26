import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";


module('Integration | Component | module-compare-plan/plan-comparison/features', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);

  test('it renders', async function(assert) {

		this.set('planGoal',[
			{name:"improve_customer_experience", selected:true,  features:[ 'know_management' , 'csat_survey' ] , class : 'default'},
			{name:"it_productivity" , selected:false, features:[ 'workflow_automation', 'canned_responses', 'analytics_basic' ]},
			{name:"optimize_it_operations" ,selected:false, features:[ 'acl_basic', 'default_sla', 'default_business' ]}
		]);

    await render(hbs`<ModuleComparePlan::PlanComparison::Features @planGoals={{this.planGoal}} @showAllFeatures={{false}} @showGoalinfo={{true}} />`);

		let feautureTitle = this.element.querySelectorAll('.goal-title');

		// Assert
		assert.dom(feautureTitle[0]).exists('first goal exists')
		.hasTagName('span')
		.hasText(this.intl.t("thp_plan.compare_plans.features.know_management"));

		// Assert
		assert.dom(feautureTitle[1]).exists('second goal exists')
		.hasTagName('span')
		.hasText(this.intl.t("thp_plan.compare_plans.features.csat_survey"));

  });
});
