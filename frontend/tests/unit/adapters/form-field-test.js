import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Unit | Adapter | form field', function (hooks) {
	setupTest(hooks);

	hooks.beforeEach(function () {
		let formFieldAdapter = this.owner.lookup('adapter:form-field');
		let requestHash = formFieldAdapter.ajaxOptions('/ticket_form_fields', 'GET');

		this.acceptLanguageRequestHeader = requestHash.headers['Accept-Language'];
	});

	test("Should set 'Accept-Language' request header", function (assert) {
		stubCurrentUser(); // stub default user with default language `en`

		assert.ok(this.acceptLanguageRequestHeader, `'Accept-Language' header is present as expected`);
		assert.equal(this.acceptLanguageRequestHeader, 'en', `'Accept-Language' header is set as 'en' as expected`);
	});

	test("Should fallback to currentAccount.language if not set in currentUser for 'Accept-Language' header", function (assert) {
		stubCurrentUser({ language: '' }); // in case language is not set in currentUser
		stubCurrentAccount(); // stub default account with default language `en`

		assert.equal(this.acceptLanguageRequestHeader, 'en',
			`'Accept-Language' header is set as 'en' as expected, fallback from currentAccount.language`
		);
	});

	test("Should fallback to 'en' if not 'language' is not set in currentUser & currentAccount, for 'Accept-Language' header", function (assert) {
		stubCurrentUser({ language: '' }); // in case language is not set in currentUser
		stubCurrentAccount({ language: '' }); // in case language is not set in currentAccount

		assert.equal(this.acceptLanguageRequestHeader, 'en',
			`'Accept-Language' header is set as 'en' as expected, fallback after currentAccount.language & currentUser.language are not set`
		);
	});
});
