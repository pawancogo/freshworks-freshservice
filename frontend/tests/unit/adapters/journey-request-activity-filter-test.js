import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import Service from '@ember/service';

module('Unit | Adapter | journey-request-activity-filter', function (hooks) {
  setupTest(hooks);

  hooks.beforeEach(function () {
    class RequestHeaderStub extends Service {
      get headers() {
        return { 'X-Custom-Header': 'custom-value' };
      }
    }
    this.owner.register('service:request-header', RequestHeaderStub);
    this.adapter = this.owner.lookup('adapter:journey-request-activity-filter');
  });

  test('it exists', function (assert) {
    assert.ok(this.adapter, 'adapter exists');
  });

  test('pathForType returns the correct path', function (assert) {
    const result = this.adapter.pathForType();
    assert.strictEqual(
      result,
      'employee_journeys/requests/activities/filters',
      'pathForType returns correct path'
    );
  });

  test('headers getter merges super.headers with requestHeaderService.headers', function (assert) {
    const headers = this.adapter.headers;

    assert.ok(headers, 'headers is defined');
    assert.strictEqual(
      headers['X-Custom-Header'],
      'custom-value',
      'requestHeaderService headers are merged'
    );
  });
});
