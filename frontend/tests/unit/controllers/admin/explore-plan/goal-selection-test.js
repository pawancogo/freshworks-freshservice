import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { ADMIN_ROUTE } from 'freshservice/constants/rails-route';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Unit | Controller | admin/explore-plan/goal-selection', function(hooks) {
  setupTest(hooks);
  setupTranslations(hooks);

  // Replace this with your real tests.
  test('it exists', function(assert) {
    let controller = this.owner.lookup('controller:admin/explore-plan/goal-selection');
    assert.ok(controller);
  });

  test('it returns correct breadcrumbs', function(assert) {
    let controller = this.owner.lookup('controller:admin/explore-plan/goal-selection');

    // Assert that adminURL is the constant
    assert.strictEqual(controller.adminURL, ADMIN_ROUTE, 'adminURL should match ADMIN_ROUTE');

    // Expected breadcrumbs
    const expected = [
      {
        title: this.intl.t('fs.admin'),
        testId: 'admin',
        href: ADMIN_ROUTE
      },
      {
        title: this.intl.t('thp_plan.explore_plan'),
        testId: 'explore-plan'
      }
    ];

    assert.deepEqual(controller.breadcrumbs, expected, 'breadcrumbs getter should return correct breadcrumb objects');
  });
});
