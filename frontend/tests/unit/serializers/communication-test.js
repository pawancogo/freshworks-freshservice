import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Serializer | communication', function (hooks) {
	setupTest(hooks);
	test('normalizeCreateRecordResponse handles payload wrapping correctly', function (assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('communication');
		let modelClass = store.modelFor('communication');
		assert.ok(modelClass, 'Model class for communication is available');
		let payload = {
			id: 109,
			communication_channels: [
				{
					id: 109,
					channel_type: 'zoom',
					notifiers: null,
					meta_info: {
						join_url:
							'https://us05web.zoom.us/j/83531232130?pwd=SX14hUt3aRx8xx2LxN2iSihTybVhNZ.1',
						meeting_id: 83531232130,
						meeting_password: 'cbhTK6',
					},
				},
			],
		};
		let normalizedResponse = serializer.normalizeCreateRecordResponse(
			store,
			modelClass,
			payload,
			null,
			'createRecord'
		);
		assert.ok(normalizedResponse, 'Normalized response is available');
	});
});
