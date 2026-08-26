import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import clientTableHeaders from 'freshservice/mirage/fixtures/workspaces/client-table-headers';

module('Unit | Serializer | workspace-table-header', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		let serializer = this.owner.lookup('serializer:workspace-table-header');
		assert.ok(serializer, 'The ClientTableHeaderSerializer exists');
	});

	test('it uses the correct module name', function (assert) {
		let serializer = this.owner.lookup('serializer:workspace-table-header');
		assert.strictEqual(
			serializer.module,
			'workspace',
			'The module name is set to "worksapce"'
		);
	});

	test('it normalizes the findAll response correctly', function (assert) {
		let serializer = this.owner.lookup('serializer:workspace-table-header');
		let store = this.owner.lookup('service:store');
		let model = store.modelFor('workspace-table-header');

		const payload = { headers: clientTableHeaders };
		const id = null;
		const requestType = 'findAll';

		const normalizedResponse = serializer.normalizeFindAllResponse(
			store,
			model,
			payload,
			id,
			requestType
		);

		assert.ok(
			normalizedResponse,
			'The normalizeFindAllResponse method returns a response'
		);
		assert.equal(
			normalizedResponse.data?.length,
			clientTableHeaders.length,
			'The response data length matches the input data length'
		);
	});

	test('it normalizes the query response correctly', function (assert) {
		let serializer = this.owner.lookup('serializer:workspace-table-header');
		let store = this.owner.lookup('service:store');
		let model = store.modelFor('workspace-table-header');

		const payload = { headers: clientTableHeaders };
		const id = null;
		const requestType = 'query';

		const normalizedResponse = serializer.normalizeQueryResponse(
			store,
			model,
			payload,
			id,
			requestType
		);

		assert.ok(
			normalizedResponse,
			'The normalizeQueryResponse method returns a response'
		);
		assert.equal(
			normalizedResponse.data?.length,
			clientTableHeaders.length,
			'The response data length matches the input data length'
		);
	});
});
