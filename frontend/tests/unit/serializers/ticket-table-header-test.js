import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | ticket table header', function (hooks) {
	setupTest(hooks);

	test('Check `normalizeFindAllResponse`', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.modelFor('ticket-table-header');
		let serializer = store.serializerFor('ticket-table-header');

		const payload = {
			'headers': [
				{
					date_only: null, default: true, field_type: null, fixed: true, frozen: true, include: null,
					key: "display_id", label: "Ticket ID", name: "display_id", nested: null, position: 4, selected: true
				},
				{
					date_only: null, default: true, field_type: null, fixed: true, frozen: true, include: null,
					key: "subject", label: "Subject", name: "ticket_subject", nested: null, position: 4, selected: true
				},
				{
					date_only: null, default: true, field_type: null, fixed: true, frozen: true, include: ['requester'],
					key: "requester.name", label: "Requester", name: "requester", nested: null, position: 4, selected: true
				}
			]
		};

		let json = serializer.normalizeResponse(store, model, payload, null, 'findAll');

		assert.equal(json.data.length, 3);
		assert.equal(json.data[0].type, 'ticket-table-header');								// `ticket-table-header`
		assert.notOk(payload.headers);																				// deleted in the serializer
		assert.ok(payload.ticket_table_headers);															// transformation happened inside serializer
		assert.equal(json.data[0].id, payload.ticket_table_headers[0].name);	// `id` has been set as `name` via the serializer
		assert.equal(json.data[0].attributes.name, 'display_id');
	});
});
