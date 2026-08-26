import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import JourneyBaseAdapter from 'freshservice/adapters/journey-base';

module('Unit | Adapter | journey-request', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    this.sinon = getSinonContext();
  });

  test('makes a POST request when query_hash is present', async function(assert) {
    assert.expect(4);

    const adapter = this.owner.lookup('adapter:journey-request');

    const ajaxStub = this.sinon.stub(adapter, 'ajax').resolves({ data: 'mocked response' });

    const query = {
      query_hash: JSON.stringify({ status: 'active' }),
      page: 1,
      per_page: 20,
      order_by: 'name',
      order_type: 'asc'
    };

    await adapter.query(null, null, { ...query });

    assert.ok(ajaxStub.calledOnce, 'ajax was called');
    
    const [url, method, options] = ajaxStub.firstCall.args;

    assert.strictEqual(method, 'POST', 'uses POST method');
    assert.strictEqual(
      url,
      '/api/_/journeys/requests/list?page=1&per_page=20&order_by=name&order_type=asc',
      'URL is correct'
    );
    assert.deepEqual(options.data, { query_hash: { status: 'active' } }, 'query_hash is correctly parsed and sent');
  });

  test('makes a POST request when advanced_query_hash is present', async function(assert) {
    assert.expect(4);

    const adapter = this.owner.lookup('adapter:journey-request');

    const ajaxStub = this.sinon.stub(adapter, 'ajax').resolves({ data: 'mocked response' });

    const advancedQueryHash = {
      all: [
        {
          condition: 'basic-filters',
          all: [
            {
              condition: 'status',
              operator: 'is_in',
              value: ['4'],
              type: 'default',
            },
          ],
        },
      ],
    };

    const query = {
      advanced_query_hash: JSON.stringify(advancedQueryHash),
      query_hash: null,
      page: 1,
      per_page: 20,
      order_by: 'created_at',
      order_type: 'desc'
    };

    await adapter.query(null, null, { ...query });

    assert.ok(ajaxStub.calledOnce, 'ajax was called');

    const [url, method, options] = ajaxStub.firstCall.args;

    assert.strictEqual(method, 'POST', 'uses POST method');
    assert.strictEqual(
      url,
      '/api/_/journeys/requests/list?page=1&per_page=20&order_by=created_at&order_type=desc',
      'URL is correct'
    );
    assert.deepEqual(
      options.data,
      { advanced_query_hash: advancedQueryHash },
      'advanced_query_hash is correctly parsed and sent'
    );
  });

  test('calls super.query when query_hash is not present', async function(assert) {
    assert.expect(1);

    const adapter = this.owner.lookup('adapter:journey-request');

    const superQueryStub = this.sinon.stub(JourneyBaseAdapter.prototype, 'query').resolves('super-query-called');

    const query = {
      page: 1,
      per_page: 10
    };

    await adapter.query(null, null, query);

    assert.ok(superQueryStub.calledOnce, 'super.query() was called');

    superQueryStub.restore();
  });

  test('getApiUrl generates correct URL with optional query params', function(assert) {
    const adapter = this.owner.lookup('adapter:journey-request');

    const query = {
      page: 2,
      per_page: 15,
      order_by: 'created_at',
      order_type: 'desc'
    };

    const url = adapter.getApiUrl(query);

    assert.strictEqual(
      url,
      '/api/_/journeys/requests/list?page=2&per_page=15&order_by=created_at&order_type=desc',
      'Correct API URL is generated'
    );
  });
});
