import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | subscriber-group', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		const store = this.owner.lookup('service:store');
		const serializer = store.serializerFor('subscriber-group');

		assert.ok(serializer);
	});

	test('normalize maps subscription fields onto the resource hash', function (assert) {
		const store = this.owner.lookup('service:store');
		const serializer = store.serializerFor('subscriber-group');
		const modelClass = store.modelFor('subscriber-group');

		const payload = {
			id: 1,
			name: 'Support Team',
			subscription: {
				service_ids: [10, 20],
				subscribe_all_services: true,
			},
		};

		const normalized = serializer.normalize(modelClass, payload);

		assert.deepEqual(normalized.data.attributes.serviceIds, [10, 20], 'service_ids are copied from subscription');
		assert.true(normalized.data.attributes.subscribeAllServices, 'subscribe_all_services is copied from subscription');
	});

	test('normalize passes through when subscription is absent', function (assert) {
		const store = this.owner.lookup('service:store');
		const serializer = store.serializerFor('subscriber-group');
		const modelClass = store.modelFor('subscriber-group');

		const payload = {
			id: 2,
			name: 'Ops Team',
		};

		const normalized = serializer.normalize(modelClass, payload);

		assert.strictEqual(normalized.data.attributes.name, 'Ops Team', 'Attributes are normalized without subscription');
	});

	test('normalize copies only service_ids when subscribe_all_services is absent', function (assert) {
		const store = this.owner.lookup('service:store');
		const serializer = store.serializerFor('subscriber-group');
		const modelClass = store.modelFor('subscriber-group');

		const normalized = serializer.normalize(modelClass, {
			id: 3,
			name: 'Partial Subscription',
			subscription: {
				service_ids: [30],
			},
		});

		assert.deepEqual(normalized.data.attributes.serviceIds, [30], 'service_ids are copied when present');
	});

	test('normalize copies only subscribe_all_services when service_ids is absent', function (assert) {
		const store = this.owner.lookup('service:store');
		const serializer = store.serializerFor('subscriber-group');
		const modelClass = store.modelFor('subscriber-group');

		const normalized = serializer.normalize(modelClass, {
			id: 4,
			name: 'Subscribe All Only',
			subscription: {
				subscribe_all_services: true,
			},
		});

		assert.true(normalized.data.attributes.subscribeAllServices, 'subscribe_all_services is copied when present');
	});

	test('serialize includes external_reference for new records', function (assert) {
		const store = this.owner.lookup('service:store');

		store.push({
			data: {
				id: '10',
				type: 'status-service',
				attributes: { name: 'Service A' },
			},
		});

		const record = store.createRecord('subscriber-group', {
			name: 'New Group',
			externalReference: { id: '7', value: 'Support Team' },
			subscribedServices: [store.peekRecord('status-service', '10')],
			subscribeAllServices: false,
			subscriberFormRouteType: 'group',
			isStakeholder: true,
		});

		const serialized = record.serialize();

		assert.deepEqual(serialized.external_reference, { id: 7 }, 'external_reference is sent on create');
		assert.deepEqual(serialized.subscription, {
			service_ids: ['10'],
			subscribe_all_services: false,
		}, 'subscription payload includes selected service ids');
		assert.notOk('subscriber_form_route_type' in serialized, 'subscriberFormRouteType is not serialized');
		assert.notOk('subscribed_service_ids' in serialized, 'subscribed_service_ids is removed from payload');
		assert.notOk('is_stakeholder' in serialized, 'is_stakeholder is removed from payload');
		assert.notOk('service_ids' in serialized, 'service_ids is moved under subscription');
		assert.notOk('subscribe_all_services' in serialized, 'subscribe_all_services is moved under subscription');
	});

	test('serialize omits external_reference for persisted records', function (assert) {
		const store = this.owner.lookup('service:store');

		store.push({
			data: [
				{
					id: '5',
					type: 'status-service',
					attributes: { name: 'Service B' },
				},
				{
					id: '99',
					type: 'subscriber-group',
					attributes: {
						name: 'Existing Group',
						subscribeAllServices: false,
						externalReference: { id: '3', value: 'Dev Team' },
					},
					relationships: {
						subscribedServices: {
							data: [{ type: 'status-service', id: '5' }],
						},
					},
				},
			],
		});

		const record = store.peekRecord('subscriber-group', '99');
		const serialized = record.serialize();

		assert.notOk('external_reference' in serialized, 'external_reference is omitted on edit');
		assert.deepEqual(serialized.subscription, {
			service_ids: ['5'],
			subscribe_all_services: false,
		}, 'subscription payload is still serialized on edit');
	});

	test('serialize omits external_reference when new record has no external id', function (assert) {
		const store = this.owner.lookup('service:store');
		const record = store.createRecord('subscriber-group', {
			name: 'No External Ref',
			externalReference: { value: 'Support Team' },
			subscribeAllServices: false,
		});

		const serialized = record.serialize();

		assert.notOk('external_reference' in serialized, 'external_reference is omitted when id is missing');
	});

	test('serialize uses empty service_ids when subscribeAllServices is true', function (assert) {
		const store = this.owner.lookup('service:store');

		store.push({
			data: {
				id: '10',
				type: 'status-service',
				attributes: { name: 'Service A' },
			},
		});

		const record = store.createRecord('subscriber-group', {
			name: 'All Services Group',
			subscribeAllServices: true,
			subscribedServices: [store.peekRecord('status-service', '10')],
		});

		const serialized = record.serialize();

		assert.deepEqual(serialized.subscription, {
			service_ids: [],
			subscribe_all_services: true,
		}, 'select-all uses empty service_ids and subscribe_all_services true');
	});

	test('serialize filters select-all sentinel id from service_ids', function (assert) {
		const store = this.owner.lookup('service:store');

		store.push({
			data: [
				{ id: '10', type: 'status-service', attributes: { name: 'Service A' } },
				{ id: '20', type: 'status-service', attributes: { name: 'Service B' } },
				{ id: '-1', type: 'status-service', attributes: { name: 'All Services' } },
			],
		});

		const record = store.createRecord('subscriber-group', {
			name: 'Filtered Group',
			subscribeAllServices: false,
			subscribedServices: [
				store.peekRecord('status-service', '10'),
				store.peekRecord('status-service', '-1'),
				store.peekRecord('status-service', '20'),
			],
		});

		const serialized = record.serialize();

		assert.deepEqual(serialized.subscription.service_ids, ['10', '20'], 'select-all sentinel id is excluded');
	});
});
