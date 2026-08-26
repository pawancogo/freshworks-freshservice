import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import syncStatuses from 'freshservice/mirage/fixtures/sync-status';
const ATTRIBUTES = {
	appUserSyncStatus: 'app_user_sync_status',
	appUserUsageSyncStatus: 'app_user_usage_sync_status',
	applicationId: 'application_id',
	configId: 'config_id',
	hasSyncStatus: 'has_sync_status',
	integrationId: 'integration_id',
	overallStatus: 'overall_status',
	successUserCount: 'success_user_count',
	totalUserCount: 'total_user_count',
}

module('Unit | Serializer | application sync status', function(hooks) {
  setupTest(hooks);

  // Replace this with your real tests.
  test('it exists', function(assert) {
    let store = this.owner.lookup('service:store');
    let serializer = store.serializerFor('application-sync-status');

    assert.ok(serializer);
  });

  test('it serializes records', function(assert) {
    let store = this.owner.lookup('service:store');
    let record = store.createRecord('application-sync-status', {});

    let serializedRecord = record.serialize();

    assert.ok(serializedRecord);
  });

	test('it normalizes the response appropriately when multiple statuses are present', function(assert) {
		let store = this.owner.lookup('service:store');
		const serializer = store.serializerFor('application-sync-status');

		let payload = {
			meta: {},
			application_sync_statuses: syncStatuses.slice(0, 50),
		};

		let json = serializer.normalizeResponse(store,
				store.modelFor('application-sync-status'), payload, null, 'findMany');

		assert.equal(json.data.length, 50);
		assert.equal(json.data[0].type, 'application-sync-status');
		// application_sync_statuses -> application_sync_status
		assert.notOk(payload.application_sync_statuses);
		assert.ok(payload.application_sync_status);
		assert.equal(json.data[0].id, payload.application_sync_status[0].application_id);

		for(let i=0; i<payload.application_sync_status.length; i++) {
			const data = json.data[i].attributes;
			const payloadData = payload.application_sync_status[i];

			Object.keys(ATTRIBUTES).forEach((attribute) => {
				const key = ATTRIBUTES[attribute];
				assert.equal(data[attribute], payloadData[key]);
			});
		}
	});

	test('it normalizes the response for single record scenario', function(assert) {
		let store = this.owner.lookup('service:store');
		const serializer = store.serializerFor('application-sync-status');

		let payload = {
			meta: {},
			application_sync_status: { ...syncStatuses[0] },
		};

		let json = serializer.normalizeResponse(store,
				store.modelFor('application-sync-status'), payload,
				syncStatuses[0].application_id, 'findRecord');

		const { included } = json;

		assert.equal(included.length, 1);
		assert.equal(included[0].type, 'application-sync-status');
		assert.ok(payload.application_sync_status);
		// obj => arr conversion in serializer
		assert.ok(Array.isArray(payload.application_sync_status));
		assert.equal(included[0].id, payload.application_sync_status[0].application_id);

		const payloadData = payload.application_sync_status[0];
		const { attributes } = included[0];

		Object.keys(ATTRIBUTES).forEach((attribute) => {
			const key = ATTRIBUTES[attribute];
			assert.equal(attributes[attribute], payloadData[key]);
		});
	});
});


