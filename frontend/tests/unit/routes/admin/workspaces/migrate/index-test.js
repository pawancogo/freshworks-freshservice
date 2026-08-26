import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { t } from 'ember-intl/test-support';

import {
	setupSinonSandbox,
	getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import commonUtils from 'freshservice/utils/common';

const TEST_CURRENT_ACCOUNT = {
  temp_features: ['organize_workspace', 'ws_configs_migration', 'ws_configs_migration'],
};

const TEST_USER = {
	isPlayGod: true,
	privileges: ['manage_workspace'],
};

module('Unit | Route | admin/workspaces/migrate/index', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.sinon = getSinonContext();
    this.flashMessages = this.owner.lookup('service:flashMessages');
    this.flashMessages.danger = this.sinon.spy();
  });

  hooks.afterEach(function () {
    this.sinon.restore();
  });

  test('it exists', function(assert) {
    let route = this.owner.lookup('route:admin/workspaces/migrate/index');
    assert.ok(route);
  });

  test('beforeModel redirects', async function (assert) {
    assert.expect(2);
    stubCurrentUser(TEST_USER);
    stubCurrentAccount(TEST_CURRENT_ACCOUNT);
    let route = this.owner.lookup('route:admin/workspaces/migrate/index');

    let transition = {
      abort: this.sinon.stub(),
    };
    await route.beforeModel(transition);

    assert.notOk(transition.abort.called, 'Transition is not aborted');
    assert.notOk(this.flashMessages.danger.called, 'No error message is shown');

  });

  test('it denies navigation if permissions are not granted', async function (assert) {
    assert.expect(4);
    stubCurrentUser( { isPlayGod: false});
    stubCurrentAccount({
      temp_features: []
    })

    let route = this.owner.lookup('route:admin/workspaces/migrate/index');

    let transition = {
      abort: this.sinon.stub(),
    };

    this.sinon.stub(commonUtils, "openUrl");

    await route.beforeModel(transition);

    assert.ok(transition.abort.calledOnce, 'Transition is aborted');
    assert.ok(this.flashMessages.danger.calledOnce, 'Error message is shown');

    assert.ok(
      this.flashMessages.danger.calledOnceWith(t('fs.errors.not_allowed')),
      'flashMessage.danger called on error'
      );
    assert.ok(commonUtils.openUrl.calledWith('admin_home'), 'Redirect to admin page if user does not have privilege');

    this.sinon.restore();
  });
  
});
