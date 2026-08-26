import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Serializer | post-incident-report', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.store = this.owner.lookup('service:store');
		this.serializer = this.store.serializerFor('post-incident-report');
	});

	test('it exists', function (assert) {
		assert.ok(this.serializer);
	});

	test('it serializes the record with state when isFreddyPirReportGenerated is true', function (assert) {
		let postIncidentReport = this.store.createRecord('post-incident-report', {
			state: 1,
		});

		let snapshot = postIncidentReport._createSnapshot();
		snapshot.adapterOptions = { isFreddyPirReportGenerated: true };

		let serializedRecord = this.serializer.serialize(snapshot);

		assert.deepEqual(
			serializedRecord,
			{ state: 1 },
			'Serialized record should only contain the state attribute'
		);
	});

	test('it serializes the record normally when isFreddyPirReportGenerated is false', async function (assert) {
		let ticketMirageModel = this.server.create('ticket', { hierarchy: 1 });
		const ticketModel = await this.store.findRecord(
			'ticket',
			ticketMirageModel.id
		);
		let postIncidentReport = this.store.createRecord('post-incident-report', {
			subject: ticketModel.subject,
			ticketId: ticketModel.displayId,
			contentHtml: `<div>New Post Incident Report<p>Subject</p><p>PIR Template</p></div>`,
		});

		let snapshot = postIncidentReport._createSnapshot();
		snapshot.adapterOptions = { isFreddyPirReportGenerated: false };

		let serializedRecord = this.serializer.serialize(snapshot);

		assert.deepEqual(
			serializedRecord.subject,
			ticketModel.subject,
			'Subject should match ticket subject'
		);
		assert.deepEqual(
			serializedRecord.ticket_id,
			ticketModel.displayId,
			'ticketId should match ticket displayId'
		);
	});
});
