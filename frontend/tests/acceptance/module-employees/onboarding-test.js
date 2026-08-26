import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';
import { set } from '@ember/object';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import OnboardingRequestFilters from 'freshservice/mirage/fixtures/onboarding-request-filters';
import FormFields from 'freshservice/mirage/fixtures/onb-ofb-request-filter-fields';

module('Acceptance | module-employees | onboarding', function (hooks) {

  setupApplicationTest(hooks);
  setupMirage(hooks);

  const STUB_ACCOUNT = {
    features: ["employee_onboarding"]
  };

  const ONB_INITIATOR = {
    isOnboardingInitiator: true
  }
  
  hooks.beforeEach(async function () {
		this.router = this.owner.lookup('service:router');
	});

  test('Allow to visit onboarding requests list for onboarding initiators', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser(ONB_INITIATOR);
    await visit('/employees/onboarding-requests');
		assert.ok(this.router.currentURL.includes('/employees/onboarding-requests'));
  });

  test('Allow to visit onboarding requests list for onboarding supervisors', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);

		stubCurrentUser();
    this.currentUser = this.owner.lookup('service:current-user');
		set(this.currentUser, 'privileges', ['view_all_onboarding_requests']);

    await visit('/employees/onboarding-requests');
		assert.ok(this.router.currentURL.includes('/employees/onboarding-requests'));
  });

  test('Do not allow to visit onboarding requests list when user does not have permission', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    await visit('/employees/onboarding-requests');
		assert.ok(this.router.currentURL.includes('/dashboard'));
	});

  test('Open my open default view for onboarding requests list', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser(ONB_INITIATOR);

    await visit('/employees/onboarding-requests');
		assert.ok(this.router.currentURL.includes('/employees/onboarding-requests/view/my_open'));
  });

  test('Open last visited view when url doesnot have view', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser(ONB_INITIATOR);
    this.server.loadFixtures('onboarding-request-filters');

    await visit('/employees/onboarding-requests/view/my_completed');
		assert.ok(this.router.currentURL.includes('/employees/onboarding-requests/view/my_completed'));

    await visit('/employees/onboarding-requests/view');
		assert.ok(this.router.currentURL.includes('/employees/onboarding-requests/view/my_completed'));

  });

  test('List page renders with data', async function (assert) {
    assert.expect(1);
    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser({ ...ONB_INITIATOR, preferences: { shortcuts_enabled: false } });
    
    this.server.get('api/_/onboarding_request_filters/all', () => {
      return {
        "onboarding_request_filter": OnboardingRequestFilters.find(item => item.id === 'all')
      };
    });

    this.server.get('api/_/onboarding_request_form_fields', () => {
      return {
        "onboarding_request_fields": FormFields
      }
    });

    this.server.initiatorEmpty = true;
    await visit('/employees/onboarding-requests/view/all');
    assert.ok(this.element.querySelector('.subject-cell').textContent, 'Cell renders')
  });
})
