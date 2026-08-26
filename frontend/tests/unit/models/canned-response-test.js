import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import TEST_DATA from 'freshservice/tests/fixtures/canned-responses/unit-test-data';

module('Unit | Model | canned-response', function(hooks) {
	setupTest(hooks);

	test('it deserializes workspace relationship', function(assert) {
		let store = this.owner.lookup('service:store');
		const wsName = 'Alpha WS';
		store.push(TEST_DATA.singleWorkspace);

		const model = store.peekRecord('canned-response', '10');
		assert.strictEqual(model.workspace.get('name'), wsName, 'workspace relationship name is deserialized');
		assert.strictEqual(model.workspace.get('id'), '8', 'workspace relationship id is deserialized');
		assert.strictEqual(model.workspace.get('state'), 'active', 'workspace relationship state is deserialized');
	});

	test('it deserializes workspaces relationship', function(assert) {
		let store = this.owner.lookup('service:store');
		store.push(TEST_DATA.multipleWorkspaces);

		const model = store.peekRecord('canned-response', '11');
		assert.strictEqual(model.workspaces.length, 3, 'workspaces relationship has correct length');
		assert.strictEqual(model.workspaces.objectAt(0).name, 'Global', 'first workspace name is correct');
		assert.strictEqual(model.workspaces.objectAt(0).id, '1', 'first workspace id is correct');

		assert.strictEqual(model.workspaces.objectAt(1).name, 'WS-8', 'second workspace name is correct');
		assert.strictEqual(model.workspaces.objectAt(1).id, '8', 'second workspace id is correct');

		assert.strictEqual(model.workspaces.objectAt(2).name, 'WS-11', 'third workspace name is correct');
		assert.strictEqual(model.workspaces.objectAt(2).id, '11', 'third workspace id is correct');
		assert.strictEqual(model.workspaces.objectAt(2).state, 'active', 'third workspace state is correct');
	});

	test('it handles both workspace and workspaces relationships', function(assert) {
		let store = this.owner.lookup('service:store');
		store.push(TEST_DATA.mixedWorkspaces);

		const model = store.peekRecord('canned-response', '12');
		assert.strictEqual(model.workspace?.name, 'Primary WS', 'single workspace relationship is deserialized');
		assert.strictEqual(model.workspace?.id, '8', 'single workspace id is correct');
		assert.strictEqual(model.workspace?.state, 'active', 'single workspace state is correct');

		assert.strictEqual(model.workspaces.length, 2, 'workspaces relationship has correct length');
		assert.strictEqual(model.workspaces.objectAt(0).name, 'Global', 'first workspace in array is correct');
		assert.strictEqual(model.workspaces.objectAt(0).id, '1', 'first workspace id is correct');
		assert.strictEqual(model.workspaces.objectAt(1).name, 'Primary WS', 'second workspace in array is correct');
		assert.strictEqual(model.workspaces.objectAt(1).id, '8', 'second workspace id is correct');
	});

	test('it handles missing workspace relationships gracefully', function(assert) {
		let store = this.owner.lookup('service:store');
		store.push(TEST_DATA.noWorkspaces);

		const model = store.peekRecord('canned-response', '13');
		assert.strictEqual(model.workspace, null, 'workspace relationship is null when not provided');
		assert.strictEqual(model.workspaces.length, 0, 'workspaces relationship is empty when not provided');
	});
});
