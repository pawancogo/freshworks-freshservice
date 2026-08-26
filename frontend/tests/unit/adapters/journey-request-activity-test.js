import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import JourneyBaseAdapter from 'freshservice/adapters/journey-base';

module('Unit | Adapter | journey-request-activity', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    this.sinon = getSinonContext();
  });

  test('makes a POST request with query_hash present', async function(assert) {
    assert.expect(4);

    const adapter = this.owner.lookup('adapter:journey-request-activity');

    const ajaxStub = this.sinon.stub(adapter, 'ajax').callsFake((calledUrl, method, options) => {
      assert.strictEqual(calledUrl, '/api/_/journeys/requests/1/activities/list?page=1&per_page=10', 'Correct URL used');
      assert.strictEqual(method, 'POST', 'POST method used');
      assert.deepEqual(options.data, { "query_hash": "abc123" }, 'Correct data sent in POST');
      return Promise.resolve({ success: true });
    });

    const query = {
      query_hash: 'abc123',
      journeyRequestId: 1,
      phaseId: 2,
      page: 1,
      per_page: 10,
      extra_param: 'test'
    };

    await adapter.query(null, null, { ...query });

    assert.ok(ajaxStub.calledOnce, 'ajax was called');
  });

  test('calls super.query when query_hash is not present', async function(assert) {
    assert.expect(1);

    const adapter = this.owner.lookup('adapter:journey-request-activity');

    const superQueryStub = this.sinon.stub(JourneyBaseAdapter.prototype, 'query').resolves('super-query-called');
    const query = {
      journeyRequestId: 1,
      phaseId: 2,
      page: 1,
      per_page: 10
    };

    const result = await adapter.query(null, null, query);

    assert.strictEqual(result, 'super-query-called', 'super.query() was called');

    superQueryStub.restore();
  });

  test('getApiUrl generates correct URL with query_hash and pagination', function(assert) {
    const adapter = this.owner.lookup('adapter:journey-request-activity');

    // adapter.host = 'https://api.example.com';

    const query = {
      query_hash: 'abc123',
      journeyRequestId: 5,
      page: 2,
      per_page: 50
    };

    const url = adapter.getApiUrl(query);

    assert.strictEqual(
      url,
      '/api/_/journeys/requests/5/activities/list?page=2&per_page=50',
      'Constructs correct URL'
    );
  });
});
