import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setProperties } from '@ember/object';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import workspace from "freshservice/utils/workspace";

module('Unit | Route | admin/instance-management/config-sets/review', function (hooks) {
  setupTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    setProperties(this, {
      route: this.owner.lookup('route:admin/instance-management/config-sets/review'),
      sinon: getSinonContext(),
    });
    this.sinon.stub(workspace, 'workspaceUrlPrefix').returns('ws/2');
    this.server.createList('config-set', 1, 'withCompletedState');
  });

  test('it exists', async function(assert) {
    assert.ok(this.route);
  });

  test('model hook: should return config page completed record', async function(assert) {
    const config = await this.route.model({ id: 1 });
    assert.equal(config.status, "completed");
  });
});
