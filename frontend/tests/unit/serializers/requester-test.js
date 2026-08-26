import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { run } from '@ember/runloop';

module('Unit | Serializer | msp | requester', function(hooks) {
  setupTest(hooks);

  test('it exists', function(assert) {
    let store = this.owner.lookup('service:store');
    let serializer = store.serializerFor('requester');
    assert.ok(serializer);
  });

  test('MSP_ENV: it serializes records', function(assert) {
    let store = this.owner.lookup('service:store');
    let serializer = store.serializerFor('requester');

    assert.expect(1)
    run(() => {
      let record = store.createRecord('requester', {
        id: '1',
        workspaceId: '123'
      });

      let snapshot = record._createSnapshot();
      snapshot.adapterOptions = { isAddNewRequesterPopUpSave: true };
      let json = serializer.serialize(snapshot);

      assert.deepEqual(json.belongs_to_workspace_ids, ['123'], 'workspace_id is serialized correctly');
    });
  });

  test('MSP_ENV: normalize method sets canSeeAllTicketsFromAssociatedDepartments to false when department_ids is empty', function(assert) {
    let store = this.owner.lookup('service:store');
    let serializer = store.serializerFor('requester');
    let modelClass = store.modelFor('requester');

    assert.expect(1);
    
    let resourceHash = {
      id: '1',
      name: 'Test Requester',
      department_ids: []
    };

    let json = serializer.normalize(modelClass, resourceHash, 'requester');

    assert.false(json.data.attributes.canSeeAllTicketsFromAssociatedDepartments, 'can_see_all_tickets_from_associated_departments is set to false when department_ids is empty');
  });

  test('MSP_ENV: normalize method sets canSeeAllTicketsFromAssociatedDepartments to false when department_ids is null', function(assert) {
    let store = this.owner.lookup('service:store');
    let serializer = store.serializerFor('requester');
    let modelClass = store.modelFor('requester');

    assert.expect(1);
    
    let resourceHash = {
      id: '1',
      name: 'Test Requester',
      department_ids: null
    };

    let json = serializer.normalize(modelClass, resourceHash, 'requester');

    assert.false(json.data.attributes.canSeeAllTicketsFromAssociatedDepartments, 'can_see_all_tickets_from_associated_departments is set to false when department_ids is null');
  });
});