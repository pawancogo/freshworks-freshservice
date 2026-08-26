import { module, test } from 'qunit';
import Service from '@ember/service';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Unit | Adapter | journey-request-filter', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    this.sinon = getSinonContext();
  });

  test('pathForType returns v1 filters path when esm_jr_contextual_fields flag is not enabled', function(assert) {
    stubCurrentAccount({ temp_features: [] });
    const adapter = this.owner.lookup('adapter:journey-request-filter');

    const result = adapter.pathForType();

    assert.strictEqual(
      result,
      'employee_journeys/requests/filters',
      'returns employee_journeys/requests/filters when advanced filters feature is off'
    );
  });

  test('pathForType returns v2 filters path when esm_jr_contextual_fields flag is enabled', function(assert) {
    stubCurrentAccount({ temp_features: ['esm_jr_contextual_fields'] });
    const adapter = this.owner.lookup('adapter:journey-request-filter');

    const result = adapter.pathForType();

    assert.strictEqual(
      result,
      'employee_journeys/requests/v2/filters',
      'returns employee_journeys/requests/v2/filters when advanced filters feature is on'
    );
  });

  test('headers includes requestHeaderService headers', function(assert) {
    stubCurrentAccount();
    class RequestHeaderStub extends Service {
      get headers() {
        return { 'Accept-Language': 'en-US', 'X-Request-Id': 'test-id' };
      }
    }
    this.owner.unregister('service:request-header');
    this.owner.register('service:request-header', RequestHeaderStub);
    const adapter = this.owner.lookup('adapter:journey-request-filter');
    const headers = adapter.headers;

    assert.strictEqual(headers['Accept-Language'], 'en-US', 'includes Accept-Language from request header service');
    assert.strictEqual(headers['X-Request-Id'], 'test-id', 'includes X-Request-Id from request header service');
  });

  test('it exists', function(assert) {
    stubCurrentAccount();
    const adapter = this.owner.lookup('adapter:journey-request-filter');
    assert.ok(adapter, 'adapter is registered');
  });
});
