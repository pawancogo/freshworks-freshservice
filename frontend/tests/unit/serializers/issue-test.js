import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | issue', function(hooks) {
  setupTest(hooks);

  test('should exist the issue serializer', function(assert) {
    let store = this.owner.lookup('service:store');
    let serializer = store.serializerFor('issue');
    assert.ok(serializer);
  });

  test('pushPayload should push the statuses as project_task_statuses in store', function(assert) {
		let payload = {
			"issues": [
				{ id: 1, title: "Project task 3", status_id: 1 },
				{ id: 2, title: "Project task 1", status_id: 2 },
				{ id: 3, title: "Project task 2", status_id: 2 },
				{ id: 4, title: "project task 4", status_id: 3 }
			],
			"statuses": [
				{ id: 1, name: 'status_1', label: "Status 1"},
				{ id: 2, name: 'status_2', label: "Status 2"},
				{ id: 3, name: 'status_3', label: "Status 3"},
			]
		};
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('issue');
		serializer.pushPayload(store, payload);

		let issueStatus = store.peekRecord('project-task-status', 1);
		assert.equal(issueStatus.name, 'status_1');
		assert.equal(issueStatus.label, 'Status 1');

		issueStatus = store.peekRecord('project-task-status', 2);
		assert.equal(issueStatus.name, 'status_2');
		assert.equal(issueStatus.label, 'Status 2');

		issueStatus = store.peekRecord('project-task-status', 3);
		assert.equal(issueStatus.name, 'status_3');
		assert.equal(issueStatus.label, 'Status 3');
  });


	test('pushPayload should push the priorites as project_task_priorities in store', function(assert) {
    let payload = {
			"issues": [
				{ id: 1, title: "Project task 3", status_id: 1 },
				{ id: 2, title: "Project task 1", status_id: 2 },
				{ id: 3, title: "Project task 2", status_id: 2 },
				{ id: 4, title: "project task 4", status_id: 3 }
			],
			"priorities": [
				{ id: 1, name: 'p1', label: "Priority Low", color: '#4312ed'},
				{ id: 2, name: 'p2', label: "Priority High", color: '#ed121a'},
			]
		};
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('issue');
		serializer.pushPayload(store, payload);

		let issuePriority = store.peekRecord('project-task-priority', 1);
		assert.equal(issuePriority.name, 'p1');
		assert.equal(issuePriority.label, 'Priority Low');
		assert.equal(issuePriority.color, '#4312ed');

		issuePriority = store.peekRecord('project-task-priority', 2);
		assert.equal(issuePriority.name, 'p2');
		assert.equal(issuePriority.color, '#ed121a');
  });


});
