import { module, test, skip } from 'qunit';
import { setupTest } from 'ember-qunit';
import config from 'freshservice/config/environment';

/** MSP model overrides (workspaceId) only load when resolver uses app/msp/models (bootstrapAccMode === 'msp'). */
const isMspMode = config.bootstrapAccMode === 'msp';
const mspTest = isMspMode ? test : skip;

module('Unit | Model | requested-item', function (hooks) {
	setupTest(hooks);

	mspTest('MSP_ENV: it exists', function (assert) {
		assert.expect(1);
		let store = this.owner.lookup('service:store');
		const requestedItem = store.createRecord('requested-item');
		assert.ok(requestedItem, 'MSP requested-item model exists');
	});

	mspTest('MSP_ENV: workspaceId returns ticket workspaceId when _workspaceId is not set', function (assert) {
		assert.expect(1);
		let store = this.owner.lookup('service:store');
		
		// Create a mock ticket with workspaceId
		const mockTicket = store.createRecord('ticket', {
			id: 123,
			workspaceId: 5
		});
		
		const requestedItem = store.createRecord('requested-item', {
			ticket: mockTicket
		});
		
		// Verify that workspaceId returns the ticket's workspaceId when _workspaceId is not set
		assert.equal(requestedItem.workspaceId, 5, 'Should return ticket workspaceId when _workspaceId is not set');
	});

	mspTest('MSP_ENV: should return workspaceId', function(assert) {
		assert.expect(1);
		let store = this.owner.lookup('service:store');
		const requestedItem = store.createRecord('requested-item', {
			workspaceId: 5
		});
		assert.equal(requestedItem.workspaceId, 5, 'Should return workspaceId');
	});

	test('serviceRequest getter returns the related ticket', function (assert) {
		assert.expect(1);
		const store = this.owner.lookup('service:store');
		const ticket = store.createRecord('ticket', { id: 99 });
		const requestedItem = store.createRecord('requested-item', { ticket });

		assert.strictEqual(requestedItem.serviceRequest, ticket, 'serviceRequest aliases ticket');
	});

	test('serviceRequest getter returns null when ticket is not set', function (assert) {
		assert.expect(1);
		const store = this.owner.lookup('service:store');
		const requestedItem = store.createRecord('requested-item');

		assert.strictEqual(requestedItem.serviceRequest, null, 'serviceRequest follows belongsTo ticket');
	});

	test('customField getter returns customFields fragment', function (assert) {
		assert.expect(1);
		const store = this.owner.lookup('service:store');
		const requestedItem = store.createRecord('requested-item');

		assert.strictEqual(
			requestedItem.customField,
			requestedItem.customFields,
			'customField aliases customFields'
		);
	});
});
