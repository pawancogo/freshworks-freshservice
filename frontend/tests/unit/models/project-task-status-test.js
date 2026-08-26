import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | project task status', function(hooks) {
  setupTest(hooks);

  test('should exists project-task-status record', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = store.createRecord('project-task-status', {});
    assert.ok(model);
  });

	test('should create a new record', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = store.createRecord('project-task-status', {
			id: '1',
			name: 'status1',
			label: 'Status one'
		});
    assert.ok(model);
		assert.equal(model.name, 'status1');
		assert.equal(model.id, '1');
		assert.equal(model.label, 'Status one');
  });

	test('should peek the record', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('project-task-status');
		const payload = {
			'project_task_statuses': [{
				id: '1',
				name: 'status1',
				label: 'Status one'
			},
			{
				id: '2',
				name: 'status2',
				label: 'Status two'
			}]
		}
		serializer.pushPayload(store, payload);

		let status1 = 	store.peekRecord('project-task-status', 1)
    assert.ok(status1);
		assert.equal(status1.id, 1);
		assert.equal(status1.name, 'status1');
		assert.equal(status1.label, 'Status one');

		let status2 = 	store.peekRecord('project-task-status', 2)
    assert.ok(status2);
		assert.equal(status2.id, 2);
		assert.equal(status2.name, 'status2');
		assert.equal(status2.label, 'Status two');
  });
});
