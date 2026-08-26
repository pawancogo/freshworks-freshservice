import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { run } from '@ember/runloop';
import sinon from 'sinon';
import * as moduleViewUtils from 'freshservice/utils/module-view';
import FieldUtils from 'freshservice/utils/field-utils';

module('Unit | Serializer | ticket-filter', function(hooks) {
  setupTest(hooks);

    hooks.beforeEach(function() {
    const store = this.owner.lookup('service:store');
    const serializer = store.serializerFor('ticket-filter');

    // Mock the imported functions from module-view utils
    const viewHashGeneratorStub = sinon.stub(moduleViewUtils, 'viewHashGenerator');
    const modifyOutgoingPayloadStub = sinon.stub(moduleViewUtils, 'modifyOutgoingPayload');
    const getViewPayloadStub = sinon.stub(moduleViewUtils, 'getViewPayload');

    // Mock FieldUtils static method
    const handlePrefixPostProcessingStub = sinon.stub(FieldUtils, 'handlePrefixPostProcessing');
    handlePrefixPostProcessingStub.returnsArg(0); // Return the input unchanged

    // Set default return values
    viewHashGeneratorStub.returns([]);
    modifyOutgoingPayloadStub.returns();
    getViewPayloadStub.returns({});

    // Set properties on test context
    this.setProperties({
      store,
      serializer,
      viewHashGeneratorStub,
      modifyOutgoingPayloadStub,
      getViewPayloadStub,
      handlePrefixPostProcessingStub
    });
  });

  hooks.afterEach(function() {
    sinon.restore();
  });

  test('it exists', function(assert) {
    assert.ok(this.serializer);
  });

  module('serialize method - line 146 queryHash logic', function() {

    test('when record.queryHash is an array, it should use the array directly', function(assert) {
      assert.expect(2);

      const mockQueryHash = [
        { condition: 'status', operator: 'is', value: 'open' },
        { condition: 'priority', operator: 'is', value: 'high' }
      ];

      run(() => {
        let record = this.store.createRecord('ticket-filter', {
          id: '1',
          queryHash: mockQueryHash
        });

        let snapshot = record._createSnapshot();
        // Set adapterOptions to trigger the else branch (non-create path)
        snapshot.adapterOptions = { modelParams: {} };

        // Mock the viewHashGenerator so we can verify it's NOT called
        this.viewHashGeneratorStub.returns([]);

        this.serializer.serialize(snapshot);

        // Verify viewHashGenerator was NOT called since queryHash is already an array
        assert.ok(this.viewHashGeneratorStub.notCalled, 'viewHashGenerator should not be called when queryHash is an array');

        // The test passes if no errors occur during serialization
        assert.ok(true, 'Serialization completed without errors');
      });
    });

    test('when record.queryHash is not an array, it should call viewHashGenerator', function(assert) {
      assert.expect(3);

      const mockQueryHashObject = {
        status: 'open',
        priority: 'high'
      };

      const expectedGeneratedHash = [
        { condition: 'status', operator: 'is', value: 'open' },
        { condition: 'priority', operator: 'is', value: 'high' }
      ];

      run(() => {
        let record = this.store.createRecord('ticket-filter', {
          id: '1',
          queryHash: mockQueryHashObject
        });

        let snapshot = record._createSnapshot();
        // Set adapterOptions to trigger the else branch (non-create path)
        snapshot.adapterOptions = { modelParams: {} };

        // Mock the viewHashGenerator to return expected hash
        this.viewHashGeneratorStub.returns(expectedGeneratedHash);

        this.serializer.serialize(snapshot);

        // Verify viewHashGenerator was called with correct parameters
        assert.ok(this.viewHashGeneratorStub.calledOnce, 'viewHashGenerator should be called when queryHash is not an array');

        const callArgs = this.viewHashGeneratorStub.getCall(0).args;
        assert.equal(callArgs[0], mockQueryHashObject, 'viewHashGenerator called with correct queryHash object');
        assert.equal(callArgs[1], 'ticket', 'viewHashGenerator called with correct module name');
      });
    });

    test('when record.queryHash is null, it should call viewHashGenerator', function(assert) {
      assert.expect(2);

      run(() => {
        let record = this.store.createRecord('ticket-filter', {
          id: '1',
          queryHash: null
        });

        let snapshot = record._createSnapshot();
        // Set adapterOptions to trigger the else branch (non-create path)
        snapshot.adapterOptions = { modelParams: {} };

        // Mock the viewHashGenerator
        this.viewHashGeneratorStub.returns([]);

        this.serializer.serialize(snapshot);

        // Verify viewHashGenerator was called
        assert.ok(this.viewHashGeneratorStub.calledOnce, 'viewHashGenerator should be called when queryHash is null');

        const callArgs = this.viewHashGeneratorStub.getCall(0).args;
        assert.equal(callArgs[0], null, 'viewHashGenerator called with null queryHash');
      });
    });

    test('when record.queryHash is undefined, it should call viewHashGenerator', function(assert) {
      assert.expect(2);

      run(() => {
        let record = this.store.createRecord('ticket-filter', {
          id: '1'
          // queryHash is undefined
        });

        let snapshot = record._createSnapshot();
        // Set adapterOptions to trigger the else branch (non-create path)
        snapshot.adapterOptions = { modelParams: {} };

        // Mock the viewHashGenerator
        this.viewHashGeneratorStub.returns([]);

        this.serializer.serialize(snapshot);

        // Verify viewHashGenerator was called
        assert.ok(this.viewHashGeneratorStub.calledOnce, 'viewHashGenerator should be called when queryHash is undefined');

        const callArgs = this.viewHashGeneratorStub.getCall(0).args;
        assert.equal(callArgs[0], undefined, 'viewHashGenerator called with undefined queryHash');
      });
    });

    test('when record.queryHash is a string, it should call viewHashGenerator', function(assert) {
      assert.expect(2);

      const mockQueryHashString = '{"status":"open"}';

      run(() => {
        let record = this.store.createRecord('ticket-filter', {
          id: '1',
          queryHash: mockQueryHashString
        });

        let snapshot = record._createSnapshot();
        // Set adapterOptions to trigger the else branch (non-create path)
        snapshot.adapterOptions = { modelParams: {} };

        // Mock the viewHashGenerator
        this.viewHashGeneratorStub.returns([]);

        this.serializer.serialize(snapshot);

        // Verify viewHashGenerator was called
        assert.ok(this.viewHashGeneratorStub.calledOnce, 'viewHashGenerator should be called when queryHash is a string');

        const callArgs = this.viewHashGeneratorStub.getCall(0).args;
        assert.equal(callArgs[0], mockQueryHashString, 'viewHashGenerator called with string queryHash');
      });
    });

    test('when record.queryHash is an empty array, it should use the array directly', function(assert) {
      assert.expect(1);

      run(() => {
        let record = this.store.createRecord('ticket-filter', {
          id: '1',
          queryHash: []
        });

        let snapshot = record._createSnapshot();
        // Set adapterOptions to trigger the else branch (non-create path)
        snapshot.adapterOptions = { modelParams: {} };

        // Mock the viewHashGenerator
        this.viewHashGeneratorStub.returns([]);

        this.serializer.serialize(snapshot);

        // Verify viewHashGenerator was NOT called since queryHash is an array (even if empty)
        assert.ok(this.viewHashGeneratorStub.notCalled, 'viewHashGenerator should not be called when queryHash is an empty array');
      });
    });
  });
});
