import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | subscriber', function (hooks) {
	setupTest(hooks);

	test('it exists', function (assert) {
		let adapter = this.owner.lookup('adapter:subscriber');
		assert.ok(adapter);
	});

	test('urlForCreateRecord uses status page id path', function (assert) {
		const adapter = this.owner.lookup('adapter:subscriber');
		adapter.host = '/api';

		const actual = adapter.urlForCreateRecord(null, {
			adapterOptions: { statusPageId: 500 }
		});

		assert.strictEqual(
			actual,
			'/api/status/pages/500/subscribers',
			'Create record endpoint includes status page id segment'
		);
	});

	test('urlForFindRecord uses status page id path', function (assert) {
		const adapter = this.owner.lookup('adapter:subscriber');
		adapter.host = '/api';

		const actual = adapter.urlForFindRecord(500, 'subscriber', {
			adapterOptions: { statusPageId: 500 }
		});

		assert.strictEqual(
			actual,
			'/api/status/pages/500/subscribers/500',
			'Find record endpoint includes status page id segment'
		);
	});

	test('urlForQuery builds status-page scoped API URL with query string', function (assert) {
		const adapter = this.owner.lookup('adapter:subscriber');
		adapter.host = '/api';

		const actual = adapter.urlForQuery({
			queryParams: { page: 2, per_page: 10 },
			adapterOptions: { statusPageId: 500 }
		});

		assert.strictEqual(
			actual,
			'/api/status/pages/500/subscribers?page=2&per_page=10',
			'Query endpoint uses status page scoped URL and preserves query params'
		);
	});
});
