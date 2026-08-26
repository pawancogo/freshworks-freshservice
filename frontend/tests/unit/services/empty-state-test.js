import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';

module('Unit | Service | empty-state', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let service = this.owner.lookup('service:empty-state');
    assert.ok(service);
  });

  test('loadSampleData calls fetch.request with correct arguments', async function(assert) {
    let service = this.owner.lookup('service:empty-state');
    let fetchStub = sinon.stub(service.fetch, 'request').resolves({});

    let module = 'tickets';
    await service.loadSampleData(module);

    assert.ok(fetchStub.calledOnce, 'fetch.request was called once');
    assert.ok(fetchStub.calledWith('load-sample-data', {
      method: 'POST',
      body: {
        modules: [module]
      }
    }), 'fetch.request was called with correct arguments');

    fetchStub.restore();
  });

  test('loadSampleData handles fetch.request rejection', async function(assert) {
    let service = this.owner.lookup('service:empty-state');
    let fetchStub = sinon.stub(service.fetch, 'request').rejects(new Error('Fetch error'));

    assert.expect(1);
    let module = 'tickets';
    try {
      await service.loadSampleData(module);
    } catch (e) {
      assert.equal(e.message, 'Fetch error', 'loadSampleData handles fetch.request rejection correctly');
    }

    fetchStub.restore();
  });

  test('shouldShowEmptyState returns correct value', function(assert) {
    let service = this.owner.lookup('service:empty-state');
    let currentAccountStub = sinon.stub(service, 'currentAccount').get(() => ({
      NARegionSignup: true,
      subscription: {
        account_in_trail: true
      },
      isSingleWsMode: true
    }));

    assert.ok(service.shouldShowEmptyState, 'shouldShowEmptyState returns true when all conditions are met');

    currentAccountStub.restore();
  });

  test('shouldShowEmptyState returns false when any condition is not met', function(assert) {
    let service = this.owner.lookup('service:empty-state');
    let currentAccountStub = sinon.stub(service, 'currentAccount').get(() => ({
      NARegionSignup: false,
      subscription: {
        account_in_trail: true
      },
      isSingleWsMode: true
    }));

    assert.notOk(service.shouldShowEmptyState, 'shouldShowEmptyState returns false when NARegionSignup is false');

    currentAccountStub.restore();
  });

  test('shouldShowEmptyState returns false when not in single workspace mode', function(assert) {
    let service = this.owner.lookup('service:empty-state');
    let currentAccountStub = sinon.stub(service, 'currentAccount').get(() => ({
      NARegionSignup: true,
      subscription: {
        account_in_trail: true
      },
      isSingleWsMode: false
    }));

    assert.notOk(service.shouldShowEmptyState, 'shouldShowEmptyState returns false when isSingleWsMode is false');

    currentAccountStub.restore();
  });

  test('shouldShowEmptyState returns false when accountInTrail is false', function(assert) {
    let service = this.owner.lookup('service:empty-state');
    let currentAccountStub = sinon.stub(service, 'currentAccount').get(() => ({
      NARegionSignup: true,
      subscription: {
        account_in_trail: false
      },
      isSingleWsMode: false
    }));

    assert.notOk(service.shouldShowEmptyState, 'shouldShowEmptyState returns false when accountInTrail is false');

    currentAccountStub.restore();
  });

  test('MSP_ENV: shouldShowEmptyStateInTickets returns true when not in single workspace mode', function(assert) {
    let service = this.owner.lookup('service:empty-state');
    let currentAccountStub = sinon.stub(service, 'currentAccount').get(() => ({
      NARegionSignup: true,
      subscription: {
        account_in_trail: true
      },
      isSingleWsMode: false
    }));

    assert.ok(service.shouldShowEmptyStateInTickets, 'shouldShowEmptyState returns true when isSingleWsMode is false');

    currentAccountStub.restore();
  });

  test('MSP_ENV: shouldShowEmptyStateInTickets returns false when any condition is not met', function(assert) {
    let service = this.owner.lookup('service:empty-state');
    let currentAccountStub = sinon.stub(service, 'currentAccount').get(() => ({
      NARegionSignup: false,
      subscription: {
        account_in_trail: true
      },
      isSingleWsMode: false
    }));

    assert.notOk(service.shouldShowEmptyStateInTickets, 'shouldShowEmptyState returns false when NARegionSignup is false');

    currentAccountStub.restore();
  });

  test('MSP_ENV: shouldShowEmptyStateInTickets returns false when accountInTrail is false', function(assert) {
    let service = this.owner.lookup('service:empty-state');
    let currentAccountStub = sinon.stub(service, 'currentAccount').get(() => ({
      NARegionSignup: true,
      subscription: {
        account_in_trail: false
      },
      isSingleWsMode: false
    }));

    assert.notOk(service.shouldShowEmptyStateInTickets, 'shouldShowEmptyState returns false when accountInTrail is false');

    currentAccountStub.restore();
  });
});