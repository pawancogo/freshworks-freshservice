import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | Fragment | status-page | status-service-settings', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createFragment('fragments/status-page/status-service-settings', {});
		assert.ok(model);
	});

	test('it has external_entity properties for ITAM mode', function (assert) {
		let store = this.owner.lookup('service:store');
		let fragment = store.createFragment('fragments/status-page/status-service-settings', {
			external_entity_id: 123,
			external_entity_type: 'device42_service',
			external_entity_name: 'Test Service'
		});

		assert.equal(fragment.external_entity_id, 123, 'external_entity_id is set correctly');
		assert.equal(fragment.external_entity_type, 'device42_service', 'external_entity_type is set correctly');
		assert.equal(fragment.external_entity_name, 'Test Service', 'external_entity_name is set correctly');
	});

	test('it has legacy properties for non-ITAM mode', function (assert) {
		let store = this.owner.lookup('service:store');
		let fragment = store.createFragment('fragments/status-page/status-service-settings', {
			external_display_id: 123,
			external_id: 456
		});

		assert.equal(fragment.external_display_id, 123, 'external_display_id is set correctly');
		assert.equal(fragment.external_id, 456, 'external_id is set correctly');
	});

	test('it has workspace_id property', function (assert) {
		let store = this.owner.lookup('service:store');
		let fragment = store.createFragment('fragments/status-page/status-service-settings', {
			workspace_id: 5
		});

		assert.equal(fragment.workspace_id, 5, 'workspace_id is set correctly');
	});

	test('external_entity properties are consistent naming', function (assert) {
		let store = this.owner.lookup('service:store');
		let fragment = store.createFragment('fragments/status-page/status-service-settings', {});

		// Check that all external_entity_* properties exist
		assert.ok('external_entity_id' in fragment, 'has external_entity_id property');
		assert.ok('external_entity_type' in fragment, 'has external_entity_type property');
		assert.ok('external_entity_name' in fragment, 'has external_entity_name property');
	});
});
