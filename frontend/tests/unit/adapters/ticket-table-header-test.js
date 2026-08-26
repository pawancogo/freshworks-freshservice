import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | ticket table header', function (hooks) {
	setupTest(hooks);

	test('Should build expected url for ticket-table-header model', function (assert) {
		let adapter = this.owner.lookup('adapter:ticket-table-header');
		let url = adapter.buildURL('ticket-table-header', null, {}, 'findAll', {});

		assert.equal(url, '/api/_/tickets/headers');
	});
});
