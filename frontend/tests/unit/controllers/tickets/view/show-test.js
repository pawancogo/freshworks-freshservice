import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { MODULE_CONFIG, SERVICE_CATALOG_CONFIG } from 'freshservice/constants/tickets/module-config';
import { PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import sinon from 'sinon';

module('Unit | Controller | tickets/view/show', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function() {
    this.controller = this.owner.lookup('controller:tickets/view/show');
    this.controller.emptyStateService = {
      shouldShowEmptyState: true,
      shouldShowEmptyStateInTickets: true
    };
    this.controller.currentUser = {
      hasAbility: sinon.stub().returns(true)
    };
  });

  test('it exists', function(assert) {
    assert.ok(this.controller);
  });

  test('MSP_ENV: showEmptyStateOnLoad returns true if shouldShowEmptyStateInTickets true', function(assert) {
    this.controller.currentAccount = {
      hasAllTicketsData: false,
      NARegionSignup: true,
      subscription: {
        account_in_trail: true
      }
    };
    assert.ok(this.controller.showEmptyStateOnLoad);
  });

  test('MSP_ENV: showEmptyStateOnLoad returns false if shouldShowEmptyStateInTickets false', function(assert) {
    this.controller.emptyStateService = {
      shouldShowEmptyState: true,
      shouldShowEmptyStateInTickets: false
    };
    this.controller.currentAccount = {
      hasAllTicketsData: false,
      NARegionSignup: true,
      subscription: {
        account_in_trail: true
      }
    };
    assert.notOk(this.controller.showEmptyStateOnLoad);
  });

  test('MSP_ENV: showEmptyStateOnLoad returns false if hasAllTicketsData true', function(assert) {
    this.controller.currentAccount = {
      hasAllTicketsData: true,
      NARegionSignup: true,
      subscription: {
        account_in_trail: true
      }
    };
    assert.notOk(this.controller.showEmptyStateOnLoad);
  });

  test('showEmptyStateOnLoad returns false if shouldShowEmptyState false', function(assert) {
    this.controller.emptyStateService = {
      shouldShowEmptyState: false,
      shouldShowEmptyStateInTickets: true
    };
    this.controller.currentAccount = {
      hasAllTicketsData: false,
      NARegionSignup: true,
      subscription: {
        account_in_trail: true
      }
    };
    assert.notOk(this.controller.showEmptyStateOnLoad);
  });

  test('showEmptyStateOnLoad returns true if shouldShowEmptyState true', function(assert) {
    this.controller.currentAccount = {
      hasAllTicketsData: false,
      NARegionSignup: true,
      subscription: {
        account_in_trail: true
      }
    };
    assert.ok(this.controller.showEmptyStateOnLoad);
  });

  test('showEmptyStateOnLoad returns false if sampleDataLoaded true', function(assert) {
    this.controller.set('sampleDataLoaded', true);
    this.controller.currentAccount = {
      hasAllTicketsData: false,
      NARegionSignup: true,
      subscription: {
        account_in_trail: true
      },
      isSingleWsMode: true
    };
    assert.notOk(this.controller.showEmptyStateOnLoad);
  });

  test('updateEmptyStateConfig updates emptyStateConfig correctly', function(assert) {
    this.controller.currentAccount = {
      hasFeature: sinon.stub().returns(true)
    };
    this.controller.currentUser = {
      hasAbility: sinon.stub().returns(true)
    };

    this.controller.updateEmptyStateConfig();

    assert.ok(this.controller.emptyStateConfig.cta.cards.some(card => card === SERVICE_CATALOG_CONFIG), 'SERVICE_CATALOG_CONFIG is added to emptyStateConfig');
    assert.ok(this.controller.emptyStateConfig.cta.cards.some(card => card.url.includes(`/ws/${PRIMARY_WORKSPACE_DISPLAY_ID}`)), 'EMPTY_STATE_EMAIL_CONFIG is added to emptyStateConfig with correct URL');
  });

  test('resetViewQueryParams resets query params correctly', function(assert) {

    this.controller.page = 2;
    this.controller.order_by = 'name';
    this.controller.order_type = 'asc';
    this.controller.query_hash = 'hash';
    this.controller.advanced_query_hash = 'advanced_hash';
    this.controller.default_query = 'default';

    this.controller.resetViewQueryParams();

    assert.equal(this.controller.page, 1, 'page is reset to 1');
    assert.equal(this.controller.order_by, undefined, 'order_by is reset to undefined');
    assert.equal(this.controller.order_type, undefined, 'order_type is reset to undefined');
    assert.equal(this.controller.query_hash, undefined, 'query_hash is reset to undefined');
    assert.equal(this.controller.advanced_query_hash, undefined, 'advanced_query_hash is reset to undefined');
    assert.equal(this.controller.default_query, undefined, 'default_query is reset to undefined');
  });

  test('updateIndexPage transitions to correct route with query params', function(assert) {
    this.controller.router = {
      transitionTo: sinon.spy()
    };

    let queryParams = { page: 2, order_by: 'name' };
    let model = { id: '1' };

    this.controller.updateIndexPage(queryParams, model);

    assert.ok(this.controller.router.transitionTo.calledOnce, 'router.transitionTo was called once');
    assert.ok(this.controller.router.transitionTo.calledWith(MODULE_CONFIG.viewRoute, model.id, { queryParams: { ...queryParams, default_query: undefined } }), 'router.transitionTo was called with correct arguments');
  });

  test('onSampleDataLoaded sets sampleDataLoaded to true', function(assert) {
    this.controller.sampleDataLoaded = false;
    this.controller.onSampleDataLoaded();

    assert.ok(this.controller.sampleDataLoaded, 'sampleDataLoaded is set to true');
  });
});
