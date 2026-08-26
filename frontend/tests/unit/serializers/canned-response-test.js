import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Serializer | canned-response', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	test('Check canned response serializer', function (assert) {
		let store = this.owner.lookup('service:store');
		let record = store.createRecord('canned-response');
		let serializedRecord = record.serialize();
		assert.ok(serializedRecord);
	});

	test('normalizeResponse handles findRecord correctly', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('canned-response');

		const payload = {
			canned_response: {
				id: '1',
				title: 'Test Response',
				content: 'Test content',
				attachments: [
					{ id: '1', name: 'attachment1.pdf' },
					{ id: '2', name: 'attachment2.jpg' }
				],
				workspaces: [
					{ id: '1', name: 'Global' },
					{ id: '2', name: 'Test Workspace' }
				]
			}
		};

		const normalizedResponse = serializer.normalizeResponse(
			store,
			store.modelFor('canned-response'),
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
			normalizedResponse.data.relationships.workspaces.data.length,
			2,
			'Has correct number of workspaces'
		);
		assert.strictEqual(
			normalizedResponse.data.relationships.attachments.data[0].type,
			'attachment',
			'Attachment type is set correctly'
		);
		assert.strictEqual(
			normalizedResponse.data.relationships.workspaces.data[0].type,
			'workspace',
			'Workspace type is set correctly'
		);
	});

	test('normalizeResponse handles non-findRecord requests', function(assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('canned-response');

		const payload = {
			canned_responses: [{
				id: '1',
				title: 'Test Response',
				content: 'Test content',
				attachments: [],
				workspaces: []
			}]
		};

		const normalizedResponse = serializer.normalizeResponse(
			store,
			store.modelFor('canned-response'),
			payload,
			null,
			'findAll'
		);

		assert.ok(normalizedResponse, 'Response is normalized');
		assert.ok(Array.isArray(normalizedResponse.data), 'Data is an array for findAll');
	});
});
