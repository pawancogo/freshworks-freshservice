import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | project task priority', function(hooks) {
  setupTest(hooks);

  test('should exists project-task-priority record', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = store.createRecord('project-task-priority', {});
    assert.ok(model);
  });

	test('should create a new record', function(assert) {
    let store = this.owner.lookup('service:store');
    let model = store.createRecord('project-task-priority', {
			id: '1',
			name: 'p1',
			label: 'Priority 1',
			color: '#1234de'
		});
    assert.ok(model);
		assert.equal(model.name, 'p1');
		assert.equal(model.id, '1');
		assert.equal(model.label, 'Priority 1');
		assert.equal(model.color, '#1234de');
  });

	test('should peek the record', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('project-task-priority');
		const payload = {
			'project_task_priorities': [{
				id: '1',
				name: 'low',
				label: 'LOW',
				color: '#12ab21'
			},
			{
				id: '2',
				name: 'high',
				label: 'HIGH',
				color: '#12ab43'
			}]
		}
		serializer.pushPayload(store, payload);

		let lowPriority = 	store.peekRecord('project-task-priority', 1)
    assert.ok(lowPriority);
		assert.equal(lowPriority.id, 1);
		assert.equal(lowPriority.name, 'low');
		assert.equal(lowPriority.label, 'LOW');
		assert.equal(lowPriority.color, '#12ab21');

		let highPriority = 	store.peekRecord('project-task-priority', 2)
    assert.ok(highPriority);
		assert.equal(highPriority.id, 2);
		assert.equal(highPriority.name, 'high');
		assert.equal(highPriority.label, 'HIGH');
		assert.equal(highPriority.color, '#12ab43');
  });
});
