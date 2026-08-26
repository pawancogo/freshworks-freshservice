import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ServicebotInstallPage from 'freshservice/tests/pages/components/admin/servicebot/install-page';
import { TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING ,TEAMS_PLAN_DISTINCT_FEATURE_MAPPING, TEAMS_MODULE_PREFIX} from 'freshservice/constants/admin/servicebot/msteams';
import { PLAN_ORDER_ARR } from 'freshservice/constants/admin/servicebot/common';

function getFeaturesLength(planTitle){
	return TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING[planTitle].length;
}

module('Integration | Component | admin/servicebot/key-features', function(hooks) {
  setupRenderingTest(hooks);

	async function renderComponent(){
		return render(hbs`<Admin::Servicebot::KeyFeatures
			@appPlanOrder={{this.appPlanOrder}}
			@appConstants={{this.appConstants}}
			@inlineMessage='test message'
		/>`);
	}

	hooks.beforeEach(function(){
		stubCurrentAccount({
			temp_features: ["csat_survey_serv"],
			subscription: {subscription_plan: 'Enterprise'},
		});
		this.currentAccount = this.owner.lookup('service:current-account');
		this.appPlanOrder = PLAN_ORDER_ARR;
		this.appConstants={
			planCumulativeFeatureMapping: TEAMS_PLAN_CUMULATIVE_FEATURE_MAPPING,
			planDistinctFeatureMapping: TEAMS_PLAN_DISTINCT_FEATURE_MAPPING,
			modulePrefix: TEAMS_MODULE_PREFIX
		};
	})

  test('it should render key-features', async function(assert) {
    await renderComponent();
    assert.ok(ServicebotInstallPage.keyFeatures.isVisible, 'should render key features');
  });

	test('it should not render plan title for Enterprise plan', async function(assert) {

    await renderComponent();

		let expectedPlanFeaturesLen = getFeaturesLength('Enterprise');

    assert.notOk(ServicebotInstallPage.maxPlan.isTitleVisible, 'should not show title for max plan');
    assert.notOk(ServicebotInstallPage.maxPlan.isCurrentPlanBadgeVisible, 'should not show currentplan badge for max plan');
    assert.equal(ServicebotInstallPage.maxPlan.features.length, expectedPlanFeaturesLen, 'should render all features of current plan');
  });

	test('it should list all plans that has atleast 1 feature when current plan is starter', async function(assert) {
		this.currentAccount.subscription.subscription_plan = 'Starter';
    await renderComponent();

		let listedPlans = ServicebotInstallPage.keyFeatures.listedPlans.map(plan=>plan.title);
		let currentPlan = ServicebotInstallPage.keyFeatures.listedPlans.findOneBy('title', 'Starter');
		let expectedPlanFeaturesLen = getFeaturesLength('Starter');
    assert.deepEqual(listedPlans, ['Starter', 'Growth', 'Enterprise'], 'should list all plans');
    assert.ok(currentPlan.isCurrentPlanBadgeVisible, 'should show currentplan badge');
    assert.equal(currentPlan.features.length, expectedPlanFeaturesLen, 'should render all features of current plan');
  });

	test('it should list all plans except Starter when current plan is Growth', async function(assert) {
		this.currentAccount.subscription.subscription_plan = 'Growth';
    await renderComponent();

		let listedPlans = ServicebotInstallPage.keyFeatures.listedPlans.map(plan=>plan.title);
		let currentPlan = ServicebotInstallPage.keyFeatures.listedPlans.findOneBy('title', 'Growth');
		let expectedPlanFeaturesLen = getFeaturesLength('Growth');
    assert.deepEqual(listedPlans, ['Growth', 'Enterprise'], 'should list all plans except Starter');
    assert.ok(currentPlan.isCurrentPlanBadgeVisible, 'should show currentplan badge');
    assert.equal(currentPlan.features.length, expectedPlanFeaturesLen, 'should render all features of current plan');
  });

	test('it should list plans except Starter and Growth when current plan is Pro', async function(assert) {
		this.currentAccount.subscription.subscription_plan = 'Pro';
    await renderComponent();

		let listedPlans = ServicebotInstallPage.keyFeatures.listedPlans.map(plan=>plan.title);
		let currentPlan = ServicebotInstallPage.keyFeatures.listedPlans.findOneBy('title', 'Pro');
		let expectedPlanFeaturesLen = getFeaturesLength('Pro');
    assert.deepEqual(listedPlans, ['Pro', 'Enterprise'], 'should list all plans except Starter');
    assert.ok(currentPlan.isCurrentPlanBadgeVisible, 'should show currentplan badge');
    assert.equal(currentPlan.features.length, expectedPlanFeaturesLen, 'should render all features of current plan');
  });
});
