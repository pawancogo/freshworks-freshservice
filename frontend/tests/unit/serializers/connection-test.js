import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

module('Unit | Serializer | connection', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	test('Check `normalizeFindAllResponse`', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.modelFor('connection');
		let serializer = store.serializerFor('connection');
		this.server.createList('connection', 10);
		let payload = {
			connections: this.server.db.connections // This accesses the created records directly
		};
		let json = serializer.normalizeResponse(store, model, payload, null, 'findAll');
		assert.equal(json.data.length, 10);
	});
});
