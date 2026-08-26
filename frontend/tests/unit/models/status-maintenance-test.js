import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { A } from '@ember/array';
import { MAINTENANCE_REMINDERS, STATUS_MAINTENANCE_STATUS } from 'freshservice/constants/admin/status-page/maintenance';
import { MAINTENANCE_STATUSES_ID_DETAILS_MAP } from 'freshservice/constants/app-components/status-page';

module('Unit | Model | status maintenance', function(hooks) {
  setupTest(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
  });

  const statusMaintenanceObject = {
    id: '1',
    title: 'Status maintenance',
    description: 'Status maintenance description',
    status: 1,
		skipAutoCloseOnEndDate: false
  };

  test('should create a new record', function(assert) {
    let model = this.store.createRecord('status-maintenance', statusMaintenanceObject);
    assert.ok(model);
		assert.equal(model.title, statusMaintenanceObject.title);
		assert.equal(model.id, statusMaintenanceObject.id);
		assert.equal(model.description, statusMaintenanceObject.description);
		assert.equal(model.status, statusMaintenanceObject.status);
		assert.equal(model.skipAutoCloseOnEndDate, statusMaintenanceObject.skipAutoCloseOnEndDate);
  });

  test('should peek the record', function(assert) {
		let serializer = this.store.serializerFor('status-maintenance');
		const payload = {
			'maintenances': [statusMaintenanceObject]
		}
		serializer.pushPayload(this.store, payload);

		let model = 	this.store.peekRecord('status-maintenance', 1)
    assert.ok(model);
		assert.equal(model.title, statusMaintenanceObject.title);
		assert.equal(model.id, statusMaintenanceObject.id);
		assert.equal(model.description, statusMaintenanceObject.description);
		assert.equal(model.status, statusMaintenanceObject.status);
  });

  test('statusDetails returns the correct status', function (assert) {
    let object = this.store.createRecord('status-maintenance', statusMaintenanceObject);
    const result = object.statusDetails;
    assert.equal(result, MAINTENANCE_STATUSES_ID_DETAILS_MAP[1], 'It returns the correct maintenance status');
	});

	test('notifyOptionsList returns the correct notify options list', function (assert) {
		let object = this.store.createRecord('status-maintenance', statusMaintenanceObject);
		const result = object.set('notifyOptionsList', A([MAINTENANCE_REMINDERS.BEFORE_ONE_DAY, MAINTENANCE_REMINDERS.BEFORE_ONE_HOUR, MAINTENANCE_REMINDERS.ON_START, MAINTENANCE_REMINDERS.ON_COMPLETE]));
		assert.deepEqual(result, A(object.notifyOptionsList), 'It returns the correct notify options list');
	});

	test('isCompleted returns true if status is completed', function (assert) {
		statusMaintenanceObject.status = STATUS_MAINTENANCE_STATUS.COMPLETED;
		let object = this.store.createRecord('status-maintenance', statusMaintenanceObject);
		assert.true(object.isCompleted, 'It returns true if status is completed');
	});
});
