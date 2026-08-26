import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Unit | Model | status page', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');
	});

	test('it exists', function (assert) {
		let model = this.store.createRecord('status-page', {});
		assert.ok(model);
	});

	test('publicURLDomain strips protocol from publicURL', function (assert) {
		// Stub the currentAccount service with full_domain
		stubCurrentAccount({
			full_domain: 'example.freshservice.com'
		});

		let model = this.store.createRecord('status-page', {
			customDomain: 'status.example.com'
		});

		let expectedDomain = 'status.example.com';
		assert.equal(model.publicURLDomain, expectedDomain, 'strips https:// protocol from publicURLDomain');
	});
});
