import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { DEFAULT_CLIENT_ID, MSP_CLIENT_ID } from 'freshservice/constants/clients/common';

module('Unit | Model | workspace', function (hooks) {
  setupTest(hooks);

  test('MSP_ENV: it identifies default client correctly', async function (assert) {
    let store = this.owner.lookup('service:store');
    const workspace = store.createRecord('workspace', { id: DEFAULT_CLIENT_ID });
    assert.true(workspace.isDefaultClient, 'Workspace is identified as default client');
    assert.false(workspace.isMSPClient, 'Workspace is not identified as MSP client');
  });

  test('MSP_ENV: it identifies MSP client correctly', function (assert) {
    let store = this.owner.lookup('service:store');
    const workspace = store.createRecord('workspace', { id: MSP_CLIENT_ID });
    assert.true(workspace.isMSPClient, 'Workspace is identified as MSP client');
    assert.false(workspace.isDefaultClient, 'Workspace is not identified as default client');
  });

  test('MSP_ENV: it identifies neither default nor MSP client', function (assert) {
    let store = this.owner.lookup('service:store');
    const workspace = store.createRecord('workspace', { id: 45 });
    assert.false(workspace.isDefaultClient, 'Workspace is not identified as default client');
    assert.false(workspace.isMSPClient, 'Workspace is not identified as MSP client');
  });
});