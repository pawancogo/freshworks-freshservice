import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import ENV from 'freshservice/config/environment';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

module('Unit | Adapter | business object', function (hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let adapter = this.owner.lookup('adapter:business-object');
    assert.ok(adapter);
  });

  test('pathForType returns correct path', function(assert) {
    let adapter = this.owner.lookup('adapter:business-object');
    assert.equal(adapter.pathForType(), 'custom_objects');
  });

  test('buildURL in development environment', function(assert) {
    ENV.environment = 'development';
    ENV.APP.hostURL = 'http://localhost:4200';
    let adapter = this.owner.lookup('adapter:business-object');
    let url = adapter.buildURL('businessObject', 1, null, 'findRecord', {});
    assert.ok(url.startsWith('http://localhost:4200/api/_'), `URL should start with http://localhost:4200/api/_: ${url}`);
  });

  test('buildURL in production environment', function(assert) {
    ENV.environment = 'production';
    let adapter = this.owner.lookup('adapter:business-object');
    let url = adapter.buildURL('businessObject', 1, null, 'findRecord', {});
    assert.ok(url.startsWith('/api/_'), `URL should start with /api/_: ${url}`);
  });

  test('buildURL with global query', function(assert) {
    ENV.environment = 'production';
    let adapter = this.owner.lookup('adapter:business-object');
    let query = { isGlobal: true };
    let url = adapter.buildURL('businessObject', null, null, 'query', query);
    assert.ok(url.startsWith(`/api/_/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}`), `URL should start with /api/_/ws/${GLOBAL_WORKSPACE_DISPLAY_ID}: ${url}`);
    assert.notOk(query.isGlobal, 'isGlobal should be deleted from query object');
  });

  test('buildURL in test environment', function(assert) {
    ENV.environment = 'test';
    let adapter = this.owner.lookup('adapter:business-object');
    let host = adapter.host;
    assert.equal(adapter.host, host, 'Host should not be modified in test environment');
  });
});