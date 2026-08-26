import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | requested-document', function(hooks) {
	setupTest(hooks);

	hooks.beforeEach(function() {
		this.store = this.owner.lookup('service:store');
		this.serializer = this.store.serializerFor('requested-document');
	});

	test('it exists', function(assert) {
		assert.ok(this.serializer, 'Serializer exists');
	});

	test('attrs configuration specifies attachment serialization as id', function(assert) {
		assert.ok(this.serializer.attrs, 'Serializer has attrs property');
		assert.ok(this.serializer.attrs.attachment, 'Serializer has attachment config');
		assert.strictEqual(
			this.serializer.attrs.attachment.serialize,
			'id',
			'Attachment serialize is set to id'
		);
	});

	test('attrs configuration specifies attachment deserialization as records', function(assert) {
		assert.strictEqual(
			this.serializer.attrs.attachment.deserialize,
			'records',
			'Attachment deserialize is set to records'
		);
	});


	test('normalize handles payload with embedded attachment', function(assert) {
		const modelClass = this.store.modelFor('requested-document');

		const payload = {
			id: 1,
			name: 'Test Document',
			status: 'completed',
			attachment: {
				id: 100,
				content_file_name: 'test.pdf'
			}
		};

		const normalized = this.serializer.normalize(modelClass, payload);

		assert.ok(normalized, 'Returns normalized data');
		assert.ok(normalized.data, 'Has data property');
		assert.strictEqual(normalized.data.id, '1', 'ID is normalized correctly');
	});

});
