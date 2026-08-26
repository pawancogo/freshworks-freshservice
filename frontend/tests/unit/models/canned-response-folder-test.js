import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | canned-response-folder', function(hooks) {
  setupTest(hooks);

  test('it deserializes workspace relationship', function(assert) {
    let store = this.owner.lookup('service:store');
    const wsName = 'Test Workspace';
    store.push({
      data: {
        id: '1',
        type: 'canned-response-folder',
        attributes: {
          name: 'Test Folder',
          type: 'personal',
          responsesCount: 5,
          workspaceId: 8
        },
        relationships: {
          workspace: {
            data: { type: 'workspace', id: '8' }
          }
        }
      },
      included: [
        {
          id: '8',
          type: 'workspace',
          attributes: {
            name: wsName,
            logo_url: null,
            state: 'active'
          }
        }
      ]
    });

    const model = store.peekRecord('canned-response-folder', '1');
    assert.strictEqual(model.workspace?.name, wsName, 'workspace relationship name is deserialized');
    assert.strictEqual(model.workspace?.id, '8', 'workspace relationship id is deserialized');
    assert.strictEqual(model.workspaceId, 8, 'workspaceId attribute is deserialized');
  });

  test('it deserializes workspaces relationship', function(assert) {
    let store = this.owner.lookup('service:store');
    store.push({
      data: {
        id: '2',
        type: 'canned-response-folder',
        attributes: {
          name: 'Multi Workspace Folder',
          type: 'general',
          responsesCount: 3,
          workspaceIds: [1, 8, 11]
        },
        relationships: {
          workspaces: {
            data: [
              { type: 'workspace', id: '1' },
              { type: 'workspace', id: '8' },
              { type: 'workspace', id: '11' }
            ]
          }
        }
      },
      included: [
        {
          id: '1',
          type: 'workspace',
          attributes: { name: 'Global', logo_url: null, state: 'active' }
        },
        {
          id: '8',
          type: 'workspace',
          attributes: { name: 'WS-8', logo_url: null, state: 'active' }
        },
        {
          id: '11',
          type: 'workspace',
          attributes: { name: 'WS-11', logo_url: null, state: 'active' }
        }
      ]
    });

    const model = store.peekRecord('canned-response-folder', '2');
    assert.strictEqual(model.workspaces.length, 3, 'workspaces relationship has correct length');
		assert.strictEqual(model.workspaces.objectAt(0).name, 'Global', 'first workspace name is correct');
    assert.strictEqual(model.workspaces.objectAt(1).name, 'WS-8', 'second workspace name is correct');
    assert.strictEqual(model.workspaces.objectAt(2).name, 'WS-11', 'third workspace name is correct');
    assert.deepEqual(model.workspaceIds.toArray(), [1, 8, 11], 'workspaceIds array is deserialized');
  });

  test('it handles missing workspace relationships gracefully', function(assert) {
    let store = this.owner.lookup('service:store');
    store.push({
      data: {
        id: '3',
        type: 'canned-response-folder',
        attributes: {
          name: 'No Workspace Folder',
          type: 'personal',
          responsesCount: 0
        }
      }
    });

    const model = store.peekRecord('canned-response-folder', '3');
    assert.strictEqual(model.workspace, null, 'workspace relationship is null when not provided');
    assert.strictEqual(model.workspaces.length, 0, 'workspaces relationship is empty when not provided');
    assert.strictEqual(model.workspaceId, undefined, 'workspaceId is undefined when not provided');
    assert.strictEqual(model.workspaceIds.length, 0, 'workspaceIds is empty when not provided');
  });
});
