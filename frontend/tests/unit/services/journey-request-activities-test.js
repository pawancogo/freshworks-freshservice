import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { MODULE_CONFIG } from 'freshservice/constants/journeys/activities/module-config';

module('Unit | Service | journey-request-activities', function (hooks) {
  setupTest(hooks);

  hooks.beforeEach(function () {
    this.service = this.owner.lookup('service:journey-request-activities');
  });

  test('it exists', function (assert) {
    assert.ok(this.service, 'service exists');
  });

  test('has store injected', function (assert) {
    assert.ok(this.service.store, 'store service is injected');
  });

  test('isViewLoading is false initially', function (assert) {
    assert.false(this.service.isViewLoading, 'isViewLoading should be false initially');
  });

  test('isViewLoading can be set', function (assert) {
    this.service.isViewLoading = true;
    assert.true(this.service.isViewLoading, 'isViewLoading can be set to true');

    this.service.isViewLoading = false;
    assert.false(this.service.isViewLoading, 'isViewLoading can be set back to false');
  });

  test('constructor sets moduleConfig to MODULE_CONFIG', function (assert) {
    assert.strictEqual(
      this.service.moduleConfig,
      MODULE_CONFIG,
      'moduleConfig is set from MODULE_CONFIG in constructor'
    );
  });
});
