import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Unit | Controller | leaderboard', function(hooks) {
  setupTest(hooks);
  setupTranslations(hooks);

  test('it exists', function(assert) {
    let controller = this.owner.lookup('controller:leaderboard');
    assert.ok(controller);
  });

  test('it returns correct breadcrumbs', function(assert) {
    let controller = this.owner.lookup('controller:leaderboard');

    const expected = [
        {
            title: this.intl.t("fs.dashboard.title"),
            testId: "dashboard-title",
            linkToPjax: {
                transitionTo: {
                    name: "dashboard.index",
                },
            }
        },
        {
            title: this.intl.t("fs.leaderboard.title"),
            testId: "leaderboard-title"
        }
    ];

    assert.deepEqual(controller.breadcrumbs, expected, 'breadcrumbs getter should return correct breadcrumb objects');
  });
});
