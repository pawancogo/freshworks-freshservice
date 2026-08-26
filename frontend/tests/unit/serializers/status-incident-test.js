import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { set } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import {
	addTicketImpactedServicesEndpoint,
	createTicketImpactedServicesForStatusServices,
	createIncidentImpactedServices,
	getStatusIncidentData,
} from 'freshservice/tests/integration/helpers/status-page/incident';
import { addGetServiceEndpoint } from 'freshservice/tests/integration/helpers/status-page/index';

module('Unit | Serializer | status incident', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		const statusIncidentProperties = await getStatusIncidentData(this, false);
		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'serializer', this.store.serializerFor('status-incident'));
		set(this, 'statusIncidentProperties', statusIncidentProperties);
	});

	test('it exists', function (assert) {
		assert.ok(this.serializer);
	});

	test('it serializes records', async function (assert) {
		await addGetServiceEndpoint(this);
		await addTicketImpactedServicesEndpoint(this);
		await createTicketImpactedServicesForStatusServices(
			this,
			this.statusIncidentProperties.statusPage.components,
			this.statusIncidentProperties.ticket
		);
		await createIncidentImpactedServices(
			this.statusIncidentProperties.statusPage.components,
			this.statusIncidentProperties.statusIncident
		);
		let impactedServices =
			this.statusIncidentProperties.statusIncident.impactedServices;
		let record = this.store.createRecord('status-incident', {
			impactedServices: impactedServices,
		});
		let serializedRecord = record.serialize();
		assert.ok(serializedRecord, 'Record is serialized');

		const mappedImpactedServices = impactedServices.map(({ id, status }) => ({
			id: +id,
			status,
		}));
		assert.deepEqual(
			serializedRecord.impacted_services,
			mappedImpactedServices,
			'Serialized impacted services is matched with model record impacted services'
		);
	});

	test('extractId constructs composite key when both status_page_id and id are present', function (assert) {
		const resourceHash = { id: 5, status_page_id: 3 };
		const compositeId = this.serializer.extractId({}, resourceHash);
		assert.equal(compositeId, '3:5', 'Returns composite status_page_id:id when both fields are present');
	});

	test('modelNameFromPayloadKey', function (assert) {
		assert.equal(
			this.serializer.modelNameFromPayloadKey('incident'),
			'status-incident',
			'Payload key is matched with status incident model name'
		);
		assert.equal(
			this.serializer.modelNameFromPayloadKey('other'),
			'other',
			'Payload key is matched with other name'
		);
	});
});
