import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

module('Acceptance | module-employees | index', function (hooks) {

  setupApplicationTest(hooks);

  const STUB_ACCOUNT = {
    features: ["employee_onboarding"]
  };

  const STUB_USER = {
    isOnboardingInitiator: true
  }

  test('When /employees url is triggered it redirects to dashboard when user does not have permission', async function (assert) {
		stubCurrentAccount(STUB_ACCOUNT);
		await visit('/employees');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/dashboard'));
	});

  test('When /employees url is triggered it redirects to onboarding requests list when user has permission', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser(STUB_USER);
    await visit('/employees');
		const router = this.owner.lookup('service:router');
		assert.ok(router.currentURL.includes('/employees/onboarding-requests'));
  });

})