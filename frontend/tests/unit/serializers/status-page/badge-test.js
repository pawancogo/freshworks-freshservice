import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { set } from '@ember/object';

module('Unit | Serializer | status page/badge', function (hooks) {
	setupTest(hooks);

	const LOGO_MOCK = {
		attachment_url: null,
		canonical_path: '/api/public/status/attachments/22c783382',
		canonical_url:
			'https://example.com/api/public/status/attachments/56c0bb9830a1e26700da695b22c783382',
		content_type: 'image/png',
		created_at: '2024-07-29T14:31:38Z',
		id: 305,
		name: 'acme.png',
		size: 2205,
		updated_at: '2024-07-29T14:31:39Z',
	};

	hooks.beforeEach(async function () {
		set(this, 'store', this.owner.lookup('service:store'));
		set(this, 'serializer', this.store.serializerFor('status-page/badge'));
	});

	test('it exists', function (assert) {
		assert.ok(this.serializer);
	});

	test('modelNameFromPayloadKey', function (assert) {
		assert.equal(
			this.serializer.modelNameFromPayloadKey('badge'),
			'status-page/badge',
			'Payload key is matched with status badge model name'
		);
		assert.equal(
			this.serializer.modelNameFromPayloadKey('badges'),
			'status-page/badge',
			'Payload key is matched with status badge model name'
		);
		assert.equal(
			this.serializer.modelNameFromPayloadKey('random'),
			'random',
			'Payload key is matched with random name'
		);
	});

	test('it serializes badge settings by style - tile', function (assert) {
		const badgeHash = {
			created_at: '2024-07-29T14:31:39Z',
			id: 'xIoese',
			name: 'dadas',
			style: 3,
			updated_at: '2024-07-29T14:31:39Z',
			updated_by: 2442,
			settings: {
				display_timestamp: true,
				text: 'text',
				status_label: 'label',
				text_color: '#ffffff',
				text_bg_color: '#ffffff',
				timestamp_color: '#ffffff',
				rounded: false,
				tile_format: 2,
			},
		};
		const record = this.store.createRecord('status-page/badge', badgeHash);
		const serializedrecord = record.serialize();
		assert.deepEqual(serializedrecord, {
			settings: {
				tile_format: 2,
				text: 'text',
				display_timestamp: true,
			},
			name: 'dadas',
			style: 3,
			logo: {
				id: null,
			},
		});
	});

	test('it serializes badge settings by style - compact', function (assert) {
		const badgeHash = {
			created_at: '2024-07-29T14:31:39Z',
			id: 'xIoese',
			name: 'dadas',
			style: 1,
			updated_at: '2024-07-29T14:31:39Z',
			updated_by: 2442,
			settings: {
				display_timestamp: true,
				text: 'text',
				status_label: 'label',
				text_color: '#ffffff',
				text_bg_color: '#ffffff',
				timestamp_color: '#ffffff',
				rounded: false,
				tile_format: 2,
			},
		};
		const record = this.store.createRecord('status-page/badge', badgeHash);
		const serializedrecord = record.serialize();
		assert.deepEqual(serializedrecord, {
			settings: {
				text_color: '#ffffff',
			},
			name: 'dadas',
			style: 1,
		});
	});

	test('it serializes badge settings by style - highlighted', function (assert) {
		const badgeHash = {
			created_at: '2024-07-29T14:31:39Z',
			id: 'xIoese',
			name: 'dadas',
			style: 2,
			updated_at: '2024-07-29T14:31:39Z',
			updated_by: 2442,
			settings: {
				display_timestamp: true,
				text: 'text',
				status_label: 'label',
				text_color: '#ffffff',
				text_bg_color: '#ffffff',
				timestamp_color: '#ffffff',
				rounded: false,
				tile_format: 2,
			},
		};
		const record = this.store.createRecord('status-page/badge', badgeHash);
		const serializedrecord = record.serialize();
		assert.deepEqual(serializedrecord, {
			settings: {
				status_label: 'label',
				text_bg_color: '#ffffff',
				text_color: '#ffffff',
				rounded: false,
				display_timestamp: true,
				timestamp_color: '#ffffff',
			},
			name: 'dadas',
			style: 2
		});
	});

	test('it normalize badge model works when logo is present', function (assert) {
		const badgeHash = {
			created_at: '2024-07-29T14:31:39Z',
			id: 'xIoese',
			name: 'dadas',
			style: 3,
			updated_at: '2024-07-29T14:31:39Z',
			updated_by: 2442,
			settings: {
				display_timestamp: true,
				text: '',
				tile_format: 2,
			},
			logo: {
				...LOGO_MOCK,
			},
		};
		let json = this.serializer.normalize(
			this.store.modelFor('status-page/badge'),
			badgeHash
		);
		assert.equal(
			json.data.relationships.logo.data.id,
			badgeHash.logo.id,
			'normalized logo(belongsTo) correctly'
		);
		assert.equal(
			json.data.attributes.name,
			badgeHash.name,
			'normalized simple attributes correctly'
		);

		//when logo is empty object
		badgeHash.logo = {};
		json = this.serializer.normalize(
			this.store.modelFor('status-page/badge'),
			badgeHash
		);
		assert.equal(
			json.data.relationships.logo.data,
			null,
			'normalized logo(belongsTo) correctly'
		);
		assert.equal(
			json.data.attributes.name,
			badgeHash.name,
			'normalized simple attributes correctly'
		);
	});
});
