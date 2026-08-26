import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
module('Unit | Service | clients', function(hooks) {
  setupTest(hooks);
  const CLIENT_LIST_VIEWS = {
    allclients: {
      "default": true,
      "id": "allclients",
      "name": "fs.common.module_views.default_views.allclients",
      "order_by": "health",
      "order_type": "desc",
      "params": {},
      "query_hash": []
    },
    active: {
      "default": true,
      "id": "active",
      "name": "fs.common.module_views.default_views.active",
      "order_by": "health",
      "order_type": "desc",
      "params": {},
      "query_hash": []
    },
    someviewId: {
      name: 'Custom View'
    }
  };
  const CLIENT_VIEW_DEFAULT = 'active';
  hooks.beforeEach(function () {
    // Mock dependencies
    this.currentAccount = this.owner.lookup('service:current-account');
    this.currentUser = this.owner.lookup('service:current-user');
    this.clientsService = this.owner.lookup('service:clients');
  });

  test('it initializes properly', function (assert) {
    let service = this.clientsService;
    assert.ok(service, 'ClientsService is initialized');
  });

  test('pageParamsPref getter and setter work as expected', function (assert) {
    let service = this.clientsService;
    const testValue = { page: 1, order_by: 'name', order_type: 'desc' };

    // Test setter
    service.pageParamsPref = testValue;
  
    assert.deepEqual(
      service.pageParamsPrefFromStorage,
      testValue,
      'pageParamsPref setter stores the value in local storage'
    );
    assert.deepEqual(
      service.pageParamsPref,
      testValue,
      'pageParamsPref setter stores the value in session storage'
    );
   
    // Test getter
    const retrievedValue = service.pageParamsPref;
    assert.deepEqual(retrievedValue, testValue, 'pageParamsPref getter retrieves the correct value');
  });

  test('getValidPerPage returns the valid perpage value', function (assert) {
    let service = this.clientsService;
    assert.equal(service.getValidPerPage(1), 1, 'getValidPerPage returns the correct value');
    assert.equal(service.getValidPerPage(30), 30, 'getValidPerPage returns the correct value');
    assert.equal(service.getValidPerPage(31), 30, 'getValidPerPage returns the correct value');
    assert.equal(service.getValidPerPage(0), 30, 'getValidPerPage returns the correct value');
    assert.equal(service.getValidPerPage(null), 30, 'getValidPerPage returns the correct value');
  });

});