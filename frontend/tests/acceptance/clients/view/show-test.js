import { module, test } from 'qunit';
import { setupApplicationTest } from 'ember-qunit';
import { visit, currentURL } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
module('Acceptance | Clients | View | show', function (hooks) {
  setupApplicationTest(hooks);
  setupMirage(hooks);
  const testAccount = {
    msp: false,
    currentWorkspaceId: 1,
    preferences: { shortcuts_enabled: false }
  };
  hooks.beforeEach(function () {
    stubCurrentAccount(testAccount);
    stubCurrentUser({
			privileges: ['view_workspace']
		});
    this.currentAccount = this.owner.lookup('service:current-account');
  });
  test('redirects to dashboard if msp is false', async function (assert) {
    stubCurrentUser({
			privileges: ['']
		});
    await visit('/clients/view/all'); 

    assert.strictEqual(
      currentURL(),
      '/dashboard/default',
      'User is redirected to the dashboard if msp is false'
    );
  });

  test('loads view and params in the model hook', async function (assert) {
    this.currentAccount.msp = true;
    await visit('/clients/view/all');

    assert.strictEqual(
      currentURL(),
      '/clients/view/all?order_by=created_at&order_type=desc',
      'Route does not redirect when msp is true'
    );
  });
});