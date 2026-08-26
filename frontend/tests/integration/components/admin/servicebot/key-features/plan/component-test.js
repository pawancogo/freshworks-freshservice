import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import ServicebotInstallPage from 'freshservice/tests/pages/components/admin/servicebot/install-page';
import { TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,TEAMS_PLAN_DISTINCT_FEATURE_MAPPING,
	TEAMS_MODULE_PREFIX } from 'freshservice/constants/admin/servicebot/msteams';
	import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

	const TEST_ACCOUNT = {
		temp_features: ["csat_survey_serv"],
	};

module('Integration | Component | admin/servicebot/key-features/plan', function(hooks) {
  setupRenderingTest(hooks);

	async function renderComponent(){
		return render(hbs`
			<Admin::Servicebot::KeyFeatures::Plan
				@appConstants={{this.appConstants}}
				@plan = {{this.plan}}
				@subscribedPlan = {{this.subscribedPlan}}
				@isMaxPlanSubscribed = {{this.isMaxPlanSubscribed}}
			/>
		`);
	}

	hooks.beforeEach(function(){
		this.appConstants={
			planCumulativeFeatureMapping: TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
			planDistinctFeatureMapping: TEAMS_PLAN_DISTINCT_FEATURE_MAPPING,
			modulePrefix: TEAMS_MODULE_PREFIX
		};
		this.plan='Starter';
		this.subscribedPlan = 'Starter';
		this.isMaxPlanSubscribed = false;
		stubCurrentAccount({temp_features: ['mee_legacy_va_migrate']});
	})

  test('it should not render plan with no features', async function(assert) {
		this.plan = 'Pro';
    await renderComponent();
		assert.notOk(ServicebotInstallPage.keyFeatures.isVisible, 'should not render plan with no features');
  });

	test('it should render plan with atleast one feature', async function(assert) {
		stubCurrentAccount(TEST_ACCOUNT);
		this.plan = 'Starter';
    await renderComponent();
		let currentPlan = ServicebotInstallPage.keyFeatures.listedPlans[0];
		assert.ok(ServicebotInstallPage.keyFeatures.isFeaturesVisible, 'should render plan with features');
		assert.equal(currentPlan.title, 'Starter', 'should render expected plan title');
		assert.ok(currentPlan.isCurrentPlanBadgeVisible, 'should render current plan badge after title');
		assert.equal(currentPlan.features.length, TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING['Starter'].length, 'should render all features of current plan');
  });

	module('When max plan is subscribed', function(hooks){
		hooks.beforeEach(function(){
			this.plan = 'Enterprise';
			this.subscribedPlan = 'Enterprise',
			this.isMaxPlanSubscribed = true;
		});

		test('it should not redner plan title and current plan badge if max-plan is subscribed', async function(assert) {
			await renderComponent();
			assert.notOk(ServicebotInstallPage.maxPlan.isTitleVisible, 'should not render title for max-plan');
			assert.notOk(ServicebotInstallPage.maxPlan.isCurrentPlanBadgeVisible, 'should not render title for max-plan');
		});

		test('it should render all features of max plan', async function(assert) {
			stubCurrentAccount(TEST_ACCOUNT);
			await renderComponent();
			assert.equal(ServicebotInstallPage.maxPlan.features.length, TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING['Enterprise'].length, 'should render all features of max plan');
		});

	})
});
