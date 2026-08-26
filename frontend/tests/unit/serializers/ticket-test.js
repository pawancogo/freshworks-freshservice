import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { run } from '@ember/runloop';

import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import ApplicationSerializer from 'freshservice/serializers/application';

module('Unit | Serializer | ticket', function (hooks) {
	setupTest(hooks);
	setupSinonSandbox(hooks);

	test('it exists', function (assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('ticket');
		assert.ok(serializer);
	});

	test('when currentAccount.isD42Enabled is true, removes assets and associated_cis_and_services_ids from serialized json', function (assert) {
		assert.expect(2);
		const sinon = getSinonContext();
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('ticket');
		// Stub the serializer's injected currentAccount so isD42Enabled is true (serializer may be cached from a previous test)
		sinon.stub(serializer.currentAccount, 'hasTempFeature').callsFake((feature) => feature === 'itam_powered_from_device42');

		let originalSerialize = ApplicationSerializer.prototype.serialize;
		sinon.stub(ApplicationSerializer.prototype, 'serialize').callsFake(function (...args) {
			let json = originalSerialize.apply(this, args);
			json.assets = json.assets || [];
			json.associated_cis_and_services_ids = json.associated_cis_and_services_ids || [];
			return json;
		});

		run(() => {
			let record = store.createRecord('ticket', {
				subject: 'Test ticket',
				assets: [{ display_id: 1 }]
			});
			let snapshot = record._createSnapshot();
			let json = serializer.serialize(snapshot);

			assert.notOk('assets' in json, 'assets should be removed when D42 is enabled');
			assert.notOk(
				'associated_cis_and_services_ids' in json,
				'associated_cis_and_services_ids should be removed when D42 is enabled'
			);
		});
	});

	test('when currentAccount.isD42Enabled is false, does not remove assets and associated_cis_and_services_ids from serialized json', function (assert) {
		assert.expect(2);
		const sinon = getSinonContext();
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('ticket');
		sinon.stub(serializer.currentAccount, 'hasTempFeature').returns(false);

		let originalSerialize = ApplicationSerializer.prototype.serialize;
		sinon.stub(ApplicationSerializer.prototype, 'serialize').callsFake(function (...args) {
			let json = originalSerialize.apply(this, args);
			json.assets = json.assets || [{ display_id: 1 }];
			json.associated_cis_and_services_ids = json.associated_cis_and_services_ids || [1, 2];
			return json;
		});

		run(() => {
			let record = store.createRecord('ticket', { subject: 'Test ticket' });
			let snapshot = record._createSnapshot();
			let json = serializer.serialize(snapshot);

			assert.ok('assets' in json, 'assets should remain when D42 is disabled');
			assert.ok(
				'associated_cis_and_services_ids' in json,
				'associated_cis_and_services_ids should remain when D42 is disabled'
			);
		});
	});
});
