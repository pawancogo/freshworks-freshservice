import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';

import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { DEFAULT_TYPE, ROLE_TYPE_TEXT_ID_MAP } from 'freshservice/constants/admin/roles/common';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Unit | Route | admin/roles/new', function (hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    stubCurrentAccount();
    setProperties(this, {
      route: this.owner.lookup('route:admin/roles/new'),
      sinon: getSinonContext(),
      currentAccount: this.owner.lookup('service:current-account')
    })
  });

  hooks.afterEach(function () {
    this.owner.destroy('service:currentAccount');
  });

  test('Check for Route Existence', function (assert) {
    assert.ok(this.route, "The route should exist.");
  });

  test('model hook: should return a new default agent role', async function (assert) {
    const role = await this.route.model({});
    assert.equal(role.roleType, DEFAULT_TYPE, "Agent role was created");
  });

  test('model hook: should create a role from the provided param', async function (assert) {
    const params = { type: 'admin' };
    const role = await this.route.model(params);
    assert.equal(role.roleType, ROLE_TYPE_TEXT_ID_MAP.admin, "Admin role was created");
  });
});
