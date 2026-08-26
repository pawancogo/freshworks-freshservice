import { /*module,*/ test, skip } from 'qunit';
import { setupTest } from 'ember-qunit';

skip('Unit | Route | admin/field_suggester', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let route = this.owner.lookup('route:admin/field-suggester');
    assert.ok(route);
  });
});
