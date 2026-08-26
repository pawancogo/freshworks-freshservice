import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | service-item', function (hooks) {
	setupTest(hooks);

	test('MSP_ENV: it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		const serviceItem = store.createRecord('service-item');
		assert.ok(serviceItem, 'MSP service-item model exists');
	});

	test('MSP_ENV: applicableToWorkspaceIds defaults to empty array', function (assert) {
		let store = this.owner.lookup('service:store');
		const serviceItem = store.createRecord('service-item');
		
		assert.ok(serviceItem.applicableToWorkspaceIds, 'applicableToWorkspaceIds should exist');
		assert.ok(Array.isArray(serviceItem.applicableToWorkspaceIds), 'applicableToWorkspaceIds should be an array');
		assert.equal(serviceItem.applicableToWorkspaceIds.length, 0, 'applicableToWorkspaceIds should default to empty array');
	});
});
