import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Serializer | article-version', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	test('Check article verison serializer', function (assert) {
		let store = this.owner.lookup('service:store');
		let record = store.createRecord('article-version')
		let serializedRecord = record.serialize();
		assert.ok(serializedRecord);
	});

	test('normalizeResponse handles findRecord correctly', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('article-version');
		
		const payload = {
			article_version: {
				id: '1',
				name: 'Test Version',
				attachments: [
					{ id: '1', name: 'attachment1.pdf' },
					{ id: '2', name: 'attachment2.jpg' }
				],
				cloud_files: [
					{ id: '1', name: 'cloudattachment1.pdf' },
					{ id: '2', name: 'cloudattachment2.jpg' },
					{ id: '3', name: 'cloudattachment3.jpg' }
				]
			}
		};

		const normalizedResponse = serializer.normalizeResponse(
			store,
			store.modelFor('article-version'),
			payload,
			'1',
			'findRecord'
		);

		assert.ok(normalizedResponse, 'Response is normalized');
		assert.strictEqual(normalizedResponse.data.id, '1', 'ID is preserved');
		assert.strictEqual(
			normalizedResponse.data.relationships.attachments.data.length,
			2,
			'Has correct number of attachments'
		);
		assert.strictEqual(
			normalizedResponse.data.relationships.cloudFiles.data.length,
			3,
			'Has correct number of cloud attachments'
		);
		assert.strictEqual(
			normalizedResponse.data.relationships.attachments.data[0].type,
			'attachment',
			'Attachment type is set correctly'
		);
		assert.strictEqual(
			normalizedResponse.data.relationships.cloudFiles.data[0].type,
			'cloud-file',
			'Cloud Attachment type is set correctly'
		);
	});

	test('normalizeResponse handles non-findRecord requests', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('article-version');
		
		const payload = {
			article_versions: [{
				id: '1',
				name: 'Test Version',
				attachments: []
			}]
		};

		const normalizedResponse = serializer.normalizeResponse(
			store,
			store.modelFor('article-version'),
			payload,
			null,
			'findAll'
		);

		assert.ok(normalizedResponse, 'Response is normalized');
		assert.ok(Array.isArray(normalizedResponse.data), 'Data is an array for findAll');
	});
});
