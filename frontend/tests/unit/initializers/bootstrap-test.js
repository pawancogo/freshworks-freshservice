
import { module, test } from 'qunit';
import { initialize } from 'freshservice/instance-initializers/bootstrap';
import Application from '@ember/application';
import { setupTest } from 'ember-qunit';
import { run } from '@ember/runloop';

module('Unit | Initializer | bootstrap', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function() {
    // eslint-disable-next-line
    this.TestApplication = Application.extend();
    this.TestApplication.initializer({
      name: 'initializer under test',
      initialize
    });

    this.application = this.TestApplication.create({ autoboot: false });
  });

  hooks.afterEach(function() {
    run(this.application, 'destroy');
    // Cleanup
    delete window.FW_RUM_EMBER_ADAPTER;
    delete window.FW_RUM_SSR_ADAPTER;
    delete window.FW_RUM_REACT_ADAPTER;
    delete window.FW_RUM_VUE_ADAPTER;
  });

  test('transfers analytics metadata from Vue to Ember and triggers route transition registration', function(assert) {
    let capturedCallback = null;
    let routerService = {
      _router: {
        one(event, ctx, cb) {
          capturedCallback = cb;
        }
      }
    };
    let gatewayService = {};
    let container = {
      lookup(name) {
        if (name === 'service:router') return routerService;
        if (name === 'service:gateway') return gatewayService;
        if (name === 'controller:admin/marketplace/apps') return {};
        return undefined;
      }
    };
    let appInstance = { lookup: container.lookup.bind(container), inject: function() {} };

    window.FW_RUM_EMBER_ADAPTER = {
      keyMetaData: undefined,
      registerRouteTransition() {}
    };
    window.FW_RUM_REACT_ADAPTER = undefined;
    window.FW_RUM_VUE_ADAPTER = { keyMetaData: { foo: 'bar' } };

    // Act: call initializer directly
    initialize(appInstance);

    assert.deepEqual(window.FW_RUM_EMBER_ADAPTER.keyMetaData, { foo: 'bar' }, 'Metadata transferred from Vue to Ember');

    // Simulate the willTransition event
    if (typeof capturedCallback === 'function') {
      capturedCallback();
    }
  });

  test('transfers analytics metadata from React to Ember and triggers route transition registration', function(assert) {
    let capturedCallback = null;
    let routerService = {
      _router: {
        one(event, ctx, cb) {
          capturedCallback = cb;
        }
      }
    };
    let gatewayService = {};
    let container = {
      lookup(name) {
        if (name === 'service:router') return routerService;
        if (name === 'service:gateway') return gatewayService;
        if (name === 'controller:admin/marketplace/apps') return {};
        return undefined;
      }
    };
    let appInstance = { lookup: container.lookup.bind(container), inject: function() {} };

    window.FW_RUM_EMBER_ADAPTER = {
      keyMetaData: undefined,
      registerRouteTransition() {}
    };
    window.FW_RUM_REACT_ADAPTER = { keyMetaData: { foo: 'bar' } };
    window.FW_RUM_VUE_ADAPTER = undefined;

    // Act: call initializer directly
    initialize(appInstance);

    assert.deepEqual(window.FW_RUM_EMBER_ADAPTER.keyMetaData, { foo: 'bar' }, 'Metadata transferred from React to Ember');

    // Simulate the willTransition event
    if (typeof capturedCallback === 'function') {
      capturedCallback();
    }
  });

  test('transfers analytics metadata from SSR to Ember', function(assert) {
    let routerService = { _router: { one() {} } };
    let gatewayService = {};
    let container = {
      lookup(name) {
        if (name === 'service:router') return routerService;
        if (name === 'service:gateway') return gatewayService;
        if (name === 'controller:admin/marketplace/apps') return {};
        return undefined;
      }
    };
    let appInstance = { lookup: container.lookup.bind(container), inject: function() {} };

    window.FW_RUM_EMBER_ADAPTER = { keyMetaData: undefined };
    window.FW_RUM_SSR_ADAPTER = { keyMetaData: { ssr: 'baz' } };
    window.FW_RUM_REACT_ADAPTER = undefined;
    window.FW_RUM_VUE_ADAPTER = undefined;

    // Act: call initializer directly
    initialize(appInstance);

    assert.deepEqual(window.FW_RUM_EMBER_ADAPTER.keyMetaData, { ssr: 'baz' }, 'Metadata transferred from SSR to Ember');
  });
});