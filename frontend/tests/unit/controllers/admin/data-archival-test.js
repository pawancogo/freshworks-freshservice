import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';

module('Unit | Controller | admin/data-archival', function(hooks) {
  setupTest(hooks);
  setupTranslations(hooks);

  // Replace this with your real tests.
  test('it exists', function(assert) {
    let controller = this.owner.lookup('controller:admin/data-archival');
    assert.ok(controller);
  });

  test('it returns correct breadcrumbs', function(assert) {
    let controller = this.owner.lookup('controller:admin/data-archival');

    const expected = [{
        title: this.intl.t("fs.module_admin.data_archival.title"),
        testId: 'data-archival-title'
    }];

    assert.deepEqual(controller.breadcrumbs, expected, 'breadcrumbs getter should return correct breadcrumb objects');
  });
});