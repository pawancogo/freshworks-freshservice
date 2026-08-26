import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';

module('Unit | Adapter | attachment', function(hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.adapter = this.owner.lookup('adapter:attachment');
	});

	test('urlForQuery returns the correct URL when ticket id was passed', function(assert) {
		const query = { ticketId: 1 };
		const expectedUrl = `${this.adapter.host}/tickets/${query.ticketId}/linked-attachments`;
		const actualUrl = this.adapter.urlForQuery(query);
		assert.equal(actualUrl, expectedUrl, 'Correct URL created to get ticket attachments');
	});

	test('urlForQuery returns the default URL when ticket id was not passed', function(assert) {
		const expectedUrl = this.adapter.host;
		const actualUrl = this.adapter.urlForQuery({});
		assert.equal(actualUrl, expectedUrl, 'Default URL created to get attachments');
	});
});
