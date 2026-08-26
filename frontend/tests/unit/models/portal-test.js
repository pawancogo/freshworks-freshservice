import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Model | portal', function (hooks) {
	setupTest(hooks);

	test('Should create a new record', function (assert) {
		let store = this.owner.lookup('service:store');
		let model = store.createRecord('portal', {
			name: 'Portal 1',
			description: 'Portal 1 description',
			logo: 'logo.png',
			mainPortal: true,
			portalDesigner: true,
			workspacesCount: 1
		});
		assert.ok(model);
		assert.equal(model.name, 'Portal 1', 'Should create portal model with name "Portal 1"');
		assert.equal(model.description, 'Portal 1 description', 'Should create portal model with with description "Portal 1 description"');
		assert.equal(model.portalUrl, '');
		assert.equal(model.workspaces.length, 0);
	});

	test('should peek the record', function (assert) {
		let store = this.owner.lookup('service:store');
		let serializer = store.serializerFor('portal');
		const payload = {
			'portals': [{
				id: '1',
				name: 'Portal 1',
				description: 'Portal 1 description',
				logo: 'logo.png',
				main_portal: true,
				portal_designer: true,
				workspaces_count: 1
			}]
		}
		serializer.pushPayload(store, payload);

		let model = store.peekRecord('portal', 1)
		assert.ok(model);
		assert.equal(model.id, 1);
		assert.equal(model.name, 'Portal 1', 'Should fetch portal name "Portal 1"');
		assert.equal(model.description, 'Portal 1 description', 'Should fetch portal description "Portal 1 description"');
	});
});
