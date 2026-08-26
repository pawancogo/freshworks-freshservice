import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | subscriber-group', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		const adapter = this.owner.lookup('adapter:subscriber-group');
		assert.ok(adapter);
	});

	test('urlForCreateRecord uses status page id path', function (assert) {
		const adapter = this.owner.lookup('adapter:subscriber-group');
		adapter.host = '/api';

		const actual = adapter.urlForCreateRecord(null, {
			adapterOptions: { statusPageId: 500 },
		});

		assert.strictEqual(
			actual,
			'/api/status/pages/500/subscriber-groups',
			'Create record endpoint includes status page id segment'
		);
	});

	test('urlForFindRecord uses status page id path', function (assert) {
		const adapter = this.owner.lookup('adapter:subscriber-group');
		adapter.host = '/api';

		const actual = adapter.urlForFindRecord('42', 'subscriber-group', {
			adapterOptions: { statusPageId: 500 },
		});

		assert.strictEqual(
			actual,
			'/api/status/pages/500/subscriber-groups/42',
			'Find record endpoint includes status page id segment'
		);
	});

	test('urlForUpdateRecord uses status page id path', function (assert) {
		const adapter = this.owner.lookup('adapter:subscriber-group');
		adapter.host = '/api';

		const actual = adapter.urlForUpdateRecord('42', 'subscriber-group', {
			adapterOptions: { statusPageId: 500 },
		});

		assert.strictEqual(
			actual,
			'/api/status/pages/500/subscriber-groups/42',
			'Update record endpoint includes status page id segment'
		);
	});

	test('urlForDeleteRecord uses status page id path', function (assert) {
		const adapter = this.owner.lookup('adapter:subscriber-group');
		adapter.host = '/api';

		const actual = adapter.urlForDeleteRecord('42', 'subscriber-group', {
			adapterOptions: { statusPageId: 500 },
		});

		assert.strictEqual(
			actual,
			'/api/status/pages/500/subscriber-groups/42',
			'Delete record endpoint includes status page id segment'
		);
	});
});
