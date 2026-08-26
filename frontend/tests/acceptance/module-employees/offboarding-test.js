import { module, test } from 'qunit';
import { visit } from '@ember/test-helpers';
import { set } from '@ember/object';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from "ember-cli-mirage/test-support";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import OffboardingRequestFilters from 'freshservice/mirage/fixtures/offboarding-request-filters';
import FormFields from 'freshservice/mirage/fixtures/onb-ofb-request-filter-fields';

module('Acceptance | module-employees | offboarding', function (hooks) {

  setupApplicationTest(hooks);
  setupMirage(hooks);

  const STUB_ACCOUNT = {
    features: ["offboarding"]
  };

  const OFB_INITIATOR = {
    isOffboardingInitiator: true
  }

  hooks.beforeEach(async function () {
		this.router = this.owner.lookup('service:router');
	});

  test('Allow to visit offboarding requests list for offboarding initiators', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser(OFB_INITIATOR);
    await visit('/employees/offboarding-requests');
		assert.ok(this.router.currentURL.includes('/employees/offboarding-requests'));
  });

  test('Allow to visit offboarding requests list for offboarding supervisors', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);

		stubCurrentUser();
    this.currentUser = this.owner.lookup('service:current-user');
		set(this.currentUser, 'privileges', ['view_all_offboarding_requests']);

    await visit('/employees/offboarding-requests');
		assert.ok(this.router.currentURL.includes('/employees/offboarding-requests'));
  });

  test('Do not allow to visit offboarding requests list when user does not have permission', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    await visit('/employees/offboarding-requests');
		assert.ok(this.router.currentURL.includes('/dashboard'));
	});

  test('Open my open default view for offboarding requests list', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser(OFB_INITIATOR);

    await visit('/employees/offboarding-requests');
		assert.ok(this.router.currentURL.includes('/employees/offboarding-requests/view/my_open'));
  });

  test('Open last visited view when url doesnot have view', async function (assert) {
    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser(OFB_INITIATOR);
    this.server.loadFixtures('offboarding-request-filters');

    await visit('/employees/offboarding-requests/view/my_completed');
		assert.ok(this.router.currentURL.includes('/employees/offboarding-requests/view/my_completed'));

    await visit('/employees/offboarding-requests/view');
		assert.ok(this.router.currentURL.includes('/employees/offboarding-requests/view/my_completed'));

  });

  test('List page renders with data', async function (assert) {
    assert.expect(1);
    stubCurrentAccount(STUB_ACCOUNT);
    stubCurrentUser({ ...OFB_INITIATOR, preferences: { shortcuts_enabled: false } });
    this.server.get('api/_/offboarding_request_filters/all', () => {
      return {
        "offboarding_request_filter": OffboardingRequestFilters.find(item => item.id === 'all')
      };
    });
    
    this.server.get('api/_/offboarding_request_form_fields', () => {
      return {
        "offboarding_request_fields": FormFields
      }
    });

    this.server.initiatorEmpty = true;
    await visit('/employees/offboarding-requests/view/all');
    assert.ok(this.element.querySelector('.subject-cell').textContent, 'Cell renders')
  });
})