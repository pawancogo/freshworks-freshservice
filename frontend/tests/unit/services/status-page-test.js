import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { DISRUPTION_TYPE } from 'freshservice/constants/admin/status-page/common';
import { A } from '@ember/array';

module('Unit | Service | status-page', function (hooks) {
	setupTest(hooks);
	
	let model;
	hooks.beforeEach(function() {
		let store = this.owner.lookup('service:store');
		model = {
			disruptionStatuses: A([
        store.createRecord('statusPage/disruptionStatus', { id: 1, name: 'Pending', type: 'Incident', position: 1 }),
        store.createRecord('statusPage/disruptionStatus', { id: 2, name: 'Resolved', type: 'Incident', position: 2 }),
        store.createRecord('statusPage/disruptionStatus', { id: 3, name: 'Inprogress', type: 'Maintenance', position: 3 }),
        store.createRecord('statusPage/disruptionStatus', { id: 4, name: 'Analysis', type: 'Maintenance', position: 4 }),
      ]),
			statusesLimits: A([
				store.createRecord('statusPage/limit', { type: DISRUPTION_TYPE.INCIDENT, limit: 5 }),
				store.createRecord('statusPage/limit', { type: DISRUPTION_TYPE.MAINTENANCE, limit: 3 }),
			]),
		};
	});
	hooks.after(function () {
		this.owner.destroy('service:store');
	});
	test('it initializes with empty statusGroups', function (assert) {
		let service = this.owner.lookup('service:status-page');

		assert.ok(service.statusGroups, 'statusGroups should be initialized');
		assert.deepEqual(
			service.statusGroups.incidentStatuses,
			[],
			'incidentStatuses should be empty'
		);
		assert.deepEqual(
			service.statusGroups.maintenanceStatuses,
			[],
			'maintenanceStatuses should be empty'
		);
	});

	test('setStatusGroupsAndLimits correctly filters statuses, detects changes, and resets state', async function (assert) {
		let service = this.owner.lookup('service:status-page');

		service.setStatusGroupsAndLimits(model);
		assert.deepEqual(
			service.statusGroups.incidentStatuses.map((s) => s.id),
			['1', '2'],
			'Incident statuses are filtered correctly'
		);
		assert.strictEqual(service.statusGroups.incidentStatuses.length, 2, 'Initial incident status count is 2');
		service.statusGroups.incidentStatuses.splice(0, 1);
		assert.strictEqual(service.statusGroups.incidentStatuses.length, 1, 'Incident status count is 1 after removing 1 item');
		assert.true(
			service.hasCustomStatusChanges,
			'Detects change in incidentStatuses'
		);
		service.resetCustomStatuses();
		assert.strictEqual(service.statusGroups.incidentStatuses.length, 2, 'Incident status count is 2 after reset');
		assert.deepEqual(
			service.statusGroups.maintenanceStatuses.map((s) => s.id),
			['3', '4'],
			'Maintenance statuses are filterd correctly'
		);
		assert.strictEqual(
			service.incidentLimits.limit,
			5,
			'Incident limit is set correctly'
		);
		assert.strictEqual(
			service.maintenanceLimits.limit,
			3,
			'Maintenance limit is set correctly'
		);
	});

});
