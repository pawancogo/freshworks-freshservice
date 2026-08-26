import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Unit | Serializer | status service', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('status-service');

		assert.ok(serializer);
	});

	test('it serializes records', function (assert) {
		let store = this.owner.lookup('service:store');
		let record = store.createRecord('status-service', {});

		let serializedRecord = record.serialize();

		assert.ok(serializedRecord);
	});

	module('normalize() with ITAM mode', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({
				hasTempFeature: (flag) => flag === 'itam_powered_from_device42'
			});
		});

		test('it sets service from external_entity_id in ITAM mode', function (assert) {
			let store = this.owner.lookup('service:store');
			let serializer = store.serializerFor('status-service');

			let payload = {
				id: 1,
				name: 'Status Service',
				settings: {
					external_entity_id: 123,
					external_entity_type: 'device42_service',
					external_entity_name: 'D42 Service Name'
				}
			};

			let normalized = serializer.normalize(store.modelFor('status-service'), payload);

			// service is a belongsTo relationship — check relationships, not attributes
			assert.equal(normalized.data.relationships.service.data?.id, '123', 'service relationship id is set from external_entity_id');
			assert.equal(normalized.data.attributes.serviceName, 'D42 Service Name', 'serviceName is set from external_entity_name');
		});

		test('it uses status service name as fallback when external_entity_name is missing', function (assert) {
			let store = this.owner.lookup('service:store');
			let serializer = store.serializerFor('status-service');

			let payload = {
				id: 1,
				name: 'Status Service',
				settings: {
					external_entity_id: 123,
					external_entity_type: 'device42_service'
					// external_entity_name is missing
				}
			};

			let normalized = serializer.normalize(store.modelFor('status-service'), payload);

			assert.equal(normalized.data.attributes.serviceName, 'Status Service', 'serviceName falls back to status service name');
		});

		test('it handles null settings in ITAM mode', function (assert) {
			let store = this.owner.lookup('service:store');
			let serializer = store.serializerFor('status-service');

			let payload = {
				id: 1,
				name: 'Status Service',
				settings: null
			};

			let normalized = serializer.normalize(store.modelFor('status-service'), payload);

			// service is null so no valid service relationship — either null data or no relationship
			const serviceRelData = normalized.data.relationships?.service?.data;
			assert.notOk(serviceRelData, 'service relationship has no data when settings is null');
			assert.equal(normalized.data.attributes.serviceName, 'Status Service', 'serviceName falls back to status service name');
		});

		test('it handles missing settings object in ITAM mode', function (assert) {
			let store = this.owner.lookup('service:store');
			let serializer = store.serializerFor('status-service');

			let payload = {
				id: 1,
				name: 'Status Service'
				// settings is undefined
			};

			let normalized = serializer.normalize(store.modelFor('status-service'), payload);

			// service is null so no valid service relationship — either null data or no relationship
			const serviceRelData = normalized.data.relationships?.service?.data;
			assert.notOk(serviceRelData, 'service relationship has no data when settings is missing');
			assert.equal(normalized.data.attributes.serviceName, 'Status Service', 'serviceName falls back to status service name');
		});
	});

	module('normalize() with legacy mode', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({
				hasTempFeature: () => false
			});
		});

		test('it sets service from external_display_id in legacy mode', function (assert) {
			let store = this.owner.lookup('service:store');
			let serializer = store.serializerFor('status-service');

			let payload = {
				id: 1,
				name: 'Status Service',
				settings: {
					external_display_id: 456,
					external_id: 456
				}
			};

			let normalized = serializer.normalize(store.modelFor('status-service'), payload);

			// service is a belongsTo relationship — check relationships, not attributes
			assert.equal(normalized.data.relationships.service.data?.id, '456', 'service relationship id is set from external_display_id');
		});

		test('it handles null settings in legacy mode', function (assert) {
			let store = this.owner.lookup('service:store');
			let serializer = store.serializerFor('status-service');

			let payload = {
				id: 1,
				name: 'Status Service',
				settings: null
			};

			let normalized = serializer.normalize(store.modelFor('status-service'), payload);

			// service is null so no valid service relationship — either null data or no relationship
			const serviceRelData = normalized.data.relationships?.service?.data;
			assert.notOk(serviceRelData, 'service relationship has no data when settings is null');
		});
	});

	module('serialize() with ITAM mode', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({
				hasTempFeature: (flag) => flag === 'itam_powered_from_device42'
			});
		});

		test('it removes legacy fields and external_entity_name from settings in ITAM mode', function (assert) {
			let store = this.owner.lookup('service:store');
			let record = store.createRecord('status-service', {
				name: 'Status Service',
				settings: store.createFragment('fragments/status-page/status-service-settings', {
					external_entity_id: 123,
					external_entity_type: 'device42_service',
					external_entity_name: 'D42 Service Name',
					external_display_id: 789,
					external_id: 456
				})
			});

			let serialized = record.serialize();

			assert.notOk('service_name' in serialized, 'service_name is removed from root');
			assert.notOk('external_display_id' in serialized.settings, 'external_display_id is removed from settings');
			assert.notOk('external_id' in serialized.settings, 'external_id is removed from settings');
			assert.notOk('external_entity_name' in serialized.settings, 'external_entity_name is removed from settings (frontend-only)');
			assert.equal(serialized.settings.external_entity_id, 123, 'external_entity_id is preserved');
			assert.equal(serialized.settings.external_entity_type, 'device42_service', 'external_entity_type is preserved');
		});
	});

	module('serialize() with legacy mode', function (hooks) {
		hooks.beforeEach(function () {
			stubCurrentAccount({
				hasTempFeature: () => false
			});
		});

		test('it removes legacy fields from settings in legacy mode', function (assert) {
			let store = this.owner.lookup('service:store');
			let record = store.createRecord('status-service', {
				name: 'Status Service',
				settings: store.createFragment('fragments/status-page/status-service-settings', {
					external_display_id: 123,
					external_id: 456,
					external_entity_id: 789,
					external_entity_type: 'device42_service',
					external_entity_name: 'D42 Service Name'
				})
			});

			let serialized = record.serialize();

			assert.notOk('service_name' in serialized, 'service_name is removed from root');
			assert.notOk('external_entity_id' in serialized.settings, 'external_entity_id is removed from settings');
			assert.notOk('external_entity_type' in serialized.settings, 'external_entity_type is removed from settings');
			assert.notOk('external_entity_name' in serialized.settings, 'external_entity_name is removed from settings');
			assert.equal(serialized.settings.external_display_id, 123, 'external_display_id is preserved');
			assert.equal(serialized.settings.external_id, 456, 'external_id is preserved');
		});

		test('it handles null settings in legacy mode serialize', function (assert) {
			let store = this.owner.lookup('service:store');
			let record = store.createRecord('status-service', {
				name: 'Status Service',
				settings: null
			});

			let serialized = record.serialize();

			assert.notOk('service_name' in serialized, 'service_name is removed from root');
			assert.notOk(serialized.settings, 'settings is null');
		});

		test('it handles undefined settings in legacy mode serialize', function (assert) {
			let store = this.owner.lookup('service:store');
			let record = store.createRecord('status-service', {
				name: 'Status Service'
				// settings is undefined
			});

			let serialized = record.serialize();

			assert.notOk('service_name' in serialized, 'service_name is removed from root');
		});
	});
});
