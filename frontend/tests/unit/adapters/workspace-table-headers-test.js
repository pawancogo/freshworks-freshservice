import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | workspace-table-header', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		let adapter = this.owner.lookup('adapter:workspace-table-header');
		assert.ok(adapter, 'The ClientTableHeaderAdapter exists');
	});

	test('it uses the correct module name', function (assert) {
		let adapter = this.owner.lookup('adapter:workspace-table-header');
		assert.equal(
			adapter.module,
			'workspace_view',
			'The module name is set to "workspace_view"'
		);
	});

	test('it generates the correct URL for findAll', function (assert) {
		let adapter = this.owner.lookup('adapter:workspace-table-header');
		let url = adapter.urlForFindAll();

		assert.equal(
			url,
			'/api/_/workspace_views/headers',
			'The URL for findAll is generated correctly'
		);
	});

	test('it generates the correct URL for query', function (assert) {
		let adapter = this.owner.lookup('adapter:workspace-table-header');
		let url = adapter.urlForQuery();

		assert.equal(
			url,
			'/api/_/workspace_views/headers',
			'The URL for query is generated correctly'
		);
	});
});
