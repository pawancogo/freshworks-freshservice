import { Factory } from 'ember-cli-mirage';

/**
 * Factory for building requested-item payloads (e.g. for validation tests).
 * Use with server.build('requested-item', overrides) to get attrs; then update schema or use in mocks.
 * Use with server.create('requested-item', overrides) to insert a record into the DB.
 *
 * You can pass item_id, custom_fields, and item (and any other attr) in overrides; they override defaults.
 *
 * Usage:
 *   server.build('requested-item', { item_id: 4204, item: validationItem.attrs, custom_fields: { custom_text: '...' } })
 *   server.create('requested-item', { item_id: 4204, item: validationItem.attrs, custom_fields: { custom_text: '...' } })
 */

export default Factory.extend({
	id(i) {
		return (i ?? 0) + 1;
	},
	from_date: null,
	to_date: null,
	item_id (value) {
		return value || null;
	},
	location: null,
	quantity: 1,
	service_request_id: 12,
	remarks: null,
	is_parent: true,
	fulfilled_quantity: 0,
	stage() {
		return { id: 1, name: 'Requested' };
	},
	cost: null,
	ticket_id: 12,
	document_fulfilled: false,
	item() {
		return {};
	},
	custom_fields() {
		return {};
	}
});
