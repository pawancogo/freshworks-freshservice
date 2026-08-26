import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import TCPRFilterSerializer from 'freshservice/Class/serializers/tcpr-filter';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { A } from '@ember/array';

const createMockSnapshot = (overrides = {}) => {
  const record = {
    queryHash: null,
    advancedQueryHash: null,
    name: 'Test View',
    visibility: 1,
    orderBy: 'created_at',
    orderType: 'desc',
    workspaceId: null,
    ...overrides.record
  };

  return {
    id: '1',
    record,
    adapterOptions: overrides.adapterOptions || { modelParams: {} },
    attributes: { ...record },
    eachAttribute(callback) {
      Object.keys(this.attributes).forEach((key) => callback(key));
    },
    changedAttributes: () => ({}),
    eachRelationship: () => {}
  };
};

module('Unit | Serializer | journey-request-filter', function(hooks) {
  setupTest(hooks);

  hooks.afterEach(function() {
    sinon.restore();
  });

  test('it exists', function(assert) {
    stubCurrentAccount({ temp_features: A([]) });
    const store = this.owner.lookup('service:store');
    const serializer = store.serializerFor('journey-request-filter');
    assert.ok(serializer);
  });

  test('serialize returns payload with advancedQueryHash when modelParams.advanced_query_hash is set', function(assert) {
    stubCurrentAccount({ temp_features: A(['esm_jr_contextual_fields']) });
    const serializer = this.owner.lookup('service:store').serializerFor('journey-request-filter');
    const advancedQueryHash = { all: [{ condition: 'status', operator: 'is_in', value: ['4'] }] };
    const snapshot = createMockSnapshot({
      record: { queryHash: [], advancedQueryHash },
      adapterOptions: { modelParams: { advanced_query_hash: JSON.stringify(advancedQueryHash) } }
    });

    const result = serializer.serialize(snapshot, {});

    assert.strictEqual(result.query_hash, null, 'query_hash should be null');
    assert.deepEqual(result.advanced_query_hash, advancedQueryHash, 'advanced_query_hash should be set');
  });

  test('serialize returns payload with advancedQueryHash when modelParams.query_hash is absent and record has advancedQueryHash', function(assert) {
    stubCurrentAccount({ temp_features: A(['esm_jr_contextual_fields']) });
    const serializer = this.owner.lookup('service:store').serializerFor('journey-request-filter');
    const advancedQueryHash = { all: [] };
    const snapshot = createMockSnapshot({
      record: { queryHash: null, advancedQueryHash },
      adapterOptions: { modelParams: {} }
    });

    const result = serializer.serialize(snapshot, {});

    assert.strictEqual(result.query_hash, null, 'query_hash should be null');
    assert.deepEqual(result.advanced_query_hash, advancedQueryHash, 'advanced_query_hash should be set');
  });

  test('serialize returns payload with queryHash when modelParams has query_hash', function(assert) {
    stubCurrentAccount({ temp_features: A(['esm_jr_contextual_fields']) });
    const serializer = this.owner.lookup('service:store').serializerFor('journey-request-filter');
    const queryHash = [{ condition: 'status', operator: 'is', value: 'open' }];
    const snapshot = createMockSnapshot({
      record: { queryHash, advancedQueryHash: { all: [] } },
      adapterOptions: { modelParams: { query_hash: JSON.stringify(queryHash) } }
    });

    const result = serializer.serialize(snapshot, {});

    assert.deepEqual(result.query_hash, queryHash, 'query_hash should be set');
    assert.strictEqual(result.advanced_query_hash, null, 'advanced_query_hash should be null');
  });

  test('serialize returns payload with queryHash when modelParams has neither and record has no advancedQueryHash', function(assert) {
    stubCurrentAccount({ temp_features: A(['esm_jr_contextual_fields']) });
    const serializer = this.owner.lookup('service:store').serializerFor('journey-request-filter');
    const queryHash = [{ condition: 'status', operator: 'is', value: 'closed' }];
    const snapshot = createMockSnapshot({
      record: { queryHash, advancedQueryHash: null },
      adapterOptions: { modelParams: {} }
    });

    const result = serializer.serialize(snapshot, {});

    assert.deepEqual(result.query_hash, queryHash, 'query_hash should be set');
    assert.strictEqual(result.advanced_query_hash, null, 'advanced_query_hash should be null');
  });

  test('serialize delegates to TCPRFilterSerializer.serialize when hasAdvancedFiltersFeature is false', function(assert) {
    stubCurrentAccount({ temp_features: A([]) });
    const serializer = this.owner.lookup('service:store').serializerFor('journey-request-filter');
    const superSerializeStub = sinon.stub(TCPRFilterSerializer.prototype, 'serialize').returns({ delegated: true });

    const queryHash = [{ condition: 'status', operator: 'is', value: 'open' }];
    const snapshot = createMockSnapshot({
      record: { queryHash },
      adapterOptions: { modelParams: {} }
    });

    const result = serializer.serialize(snapshot, {});

    assert.true(superSerializeStub.calledOnce, 'super.serialize (TCPRFilterSerializer) was called');
    assert.deepEqual(result, { delegated: true }, 'returns result from parent serializer');
  });

  test('_handleRecord returns without calling super when hasAdvancedFiltersFeature is true', function(assert) {
    stubCurrentAccount({ temp_features: A(['esm_jr_contextual_fields']) });
    const serializer = this.owner.lookup('service:store').serializerFor('journey-request-filter');
    const superHandleRecordStub = sinon.stub(TCPRFilterSerializer.prototype, '_handleRecord');

    const payload = { journey_request_filter: { query_hash: [], advanced_query_hash: null } };

    serializer._handleRecord(payload);

    assert.false(superHandleRecordStub.called, 'super._handleRecord is not called when hasAdvancedFiltersFeature is true');
  });

  test('_handleRecord calls super._handleRecord when hasAdvancedFiltersFeature is false', function(assert) {
    stubCurrentAccount({ temp_features: A([]) });
    const serializer = this.owner.lookup('service:store').serializerFor('journey-request-filter');
    const superHandleRecordStub = sinon.stub(TCPRFilterSerializer.prototype, '_handleRecord');

    const payload = { journey_request_filter: { query_hash: [], advanced_query_hash: null } };

    serializer._handleRecord(payload);

    assert.true(superHandleRecordStub.calledOnce, 'super._handleRecord is called when hasAdvancedFiltersFeature is false');
    assert.deepEqual(superHandleRecordStub.firstCall.args, [payload], 'super._handleRecord is called with payload');
  });
});
