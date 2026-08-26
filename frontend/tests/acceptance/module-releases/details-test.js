import { module, test } from 'qunit';
import { visit, currentURL } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import EntityDetails from 'freshservice/tests/pages/components/module-common/details';

const TEST_USER = {
  preferences: { shortcuts_enabled: true },
  privileges: ['create_releases', 'view_releases'],
};

const TEST_ACCOUNT = {
  features: ['itil_modules'],
  temp_features: [],
};

module('Acceptance | module-releases/details', function(hooks) {
  setupApplicationTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks, {});

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    this.moment = this.owner.lookup('service:moment');

    let requester = this.server.create('requester');
    let workspace = this.server.create('workspace', { id: 2 });
    let releases = this.server.createList('release', 5, { requester_id: requester.id, workspace_id: workspace.id });

    this.model = await this.store.findRecord('release', releases[0].id, { include: 'requester,stats' });

    stubCurrentAccount(TEST_ACCOUNT);
    stubCurrentUser(TEST_USER);

    this.store.pushPayload({ workspace });
  });

  test('Should load realease show page', async function(assert) {
    await visit('/releases/1');
    assert.equal(currentURL(), '/releases/1?current_tab=details');
  });

  test('Should be able to navigate to next/prev pages', async function(assert) {
    await visit('/releases/2');
    assert.equal(currentURL(), '/releases/2?current_tab=details');
    assert.ok(EntityDetails.hasPrevItem);
    assert.ok(EntityDetails.hasNextItem);
    await EntityDetails.goToNextAdjacentPage();
    assert.equal(currentURL(), '/releases/3?current_tab=details');
    await EntityDetails.goToPrevAdjacentPage();
    assert.equal(currentURL(), '/releases/2?current_tab=details');
  });
});
