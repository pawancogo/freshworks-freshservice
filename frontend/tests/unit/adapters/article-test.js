import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | article', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.adapter = this.owner.lookup('adapter:article');
	});

	test('urlForQuery appends /filter and removes status_filter when status_filter is true', function (assert) {
		this.adapter.host = 'https://api.example.com/solutions/articles/filter';

		const baselineUrl = this.adapter.urlForQuery({}, 'article');

		const query = { status_filter: true, page: 1 };
		const url = this.adapter.urlForQuery(query, 'article');

		assert.equal(url, `${baselineUrl}/filter`, 'appends /filter for lifecycle status filter requests');
		assert.false(Object.prototype.hasOwnProperty.call(query, 'status_filter'), 'should remove status_filter from query');
		assert.equal(query.page, 1, 'should keep other query params');
	});

	
});
