import { Factory } from 'ember-cli-mirage';

/**
 * Factory for generating service catalog items.
 * Use instead of loading the full service-items fixture when tests need only specific items.
 *
 * Usage:
 *   server.create('service-item', { id: 4204, name: 'Validation Item', custom_fields: [fieldSchema] })
 *   server.create('service-item', 'bundle', { id: 100, name: 'Bundle Item' })
 *   server.createList('service-item', 3)
 */
const DEFAULT_ICON_DETAIL = {
	name: 'services-default.png',
	type: 'image/png',
	url: 'http://localhost.freshservice-dev.com:3000/assets/cdn-ignored/sprites/service-catalog/services-default.png'
};

export default Factory.extend({
	id(i) {
		return (i ?? 0) + 1;
	},

	display_id() {
		return this.id;
	},

	name(i) {
		return `Service Item ${i ?? this.id}`;
	},

	delivery_time: null,
	category_id: 1,
	quantity: null,
	icon_name: 'service-catalog-services-default',
	item_type: 1,
	ci_type_id: null,
	cost_visibility: true,
	delivery_time_visibility: false,
	allow_attachments: false,
	allow_quantity: false,
	is_bundle: false,
	create_child: false,
	cost: null,
	short_description: '',
	form_id() {
		return this.id;
	},
	deleted: false,
	workspace_id: 2,
	attachment_mandatory: false,

	icon_detail() {
		return { ...DEFAULT_ICON_DETAIL };
	},

	custom_fields() {
		return [];
	},
});
