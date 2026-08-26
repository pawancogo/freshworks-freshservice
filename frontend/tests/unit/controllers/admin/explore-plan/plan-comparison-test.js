import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { MODULE_URLS } from 'freshservice/utils/common';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Unit | Controller | admin/explore-plan/plan-comparison', function(hooks) {
  setupTest(hooks);
  setupTranslations(hooks);

  // Replace this with your real tests.
  test('it exists', function(assert) {
    let controller = this.owner.lookup('controller:admin/explore-plan/plan-comparison');
    assert.ok(controller);
  });

  test('it returns correct breadcrumbs', function(assert) {
    let controller = this.owner.lookup('controller:admin/explore-plan/plan-comparison');

    // Assert that adminURL is the constant
    assert.strictEqual(controller.adminHomeUrl, MODULE_URLS.admin_home, 'adminURL should match ADMIN_ROUTE');

    // Expected breadcrumbs
    const expected = [
        {
            title: this.intl.t("fs.admin"),
            testId: "admin",
            href: "/" + MODULE_URLS.admin_home
        },
        {
            title: this.intl.t("thp_plan.explore_plan"),
            testId: "explore_plan",
            linkToPjax: {
                transitionTo: {
                    name: "admin.explore-plan.goal-selection",
                },
            }
        },
        {
            title: this.intl.t("thp_plan.compare_plans.page_title"),
            testId: "compare-plans-page-title"
        }
    ];

    assert.deepEqual(controller.breadcrumbs, expected, 'breadcrumbs getter should return correct breadcrumb objects');
  });
});
