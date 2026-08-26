import sinon from 'sinon';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';

import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";

module('Unit | Route | agents-skills/associate', function (hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);
  setupMirage(hooks);

  let postMessageStub;

  hooks.beforeEach(function () {
    postMessageStub = sinon.stub(window.parent, 'postMessage');
  });

  hooks.afterEach(function () {
    postMessageStub.restore();
  });

  test('beforeModel aborts transition and shows danger flash if itsm_irp_agent_skills erm flag not enabled for account', function (assert) {
    stubCurrentAccount({ temp_features: [] });
    const transition = { abort: sinon.spy() };
    const route = this.owner.lookup('route:agents-skills/associate');
    route.beforeModel(transition);

    assert.ok(transition.abort.calledOnce, 'Transition is aborted');
    const postMessageArgs = postMessageStub.getCall(0).args[0];
    assert.ok(postMessageStub.calledOnce, 'Error flash message is shown');
    assert.strictEqual(postMessageArgs.action, 'close', 'Post message action should be close');
    assert.strictEqual(postMessageArgs.channel, 'userSkillsAssociate', 'Post message channel should be userSkillsList');
    assert.strictEqual(postMessageArgs.payload.actionType, 'REDIRECT_ON_ERROR', 'action type should be REDIRECT_ON_ERROR');
    assert.strictEqual(postMessageArgs.payload.redirectUrl, '/agents', 'redirectUrl should be /agents');
  });

  test('beforeModel aborts transition and shows danger flash if current user does not have view_agents privileges', function (assert) {
    stubCurrentAccount({ temp_features: ['itsm_irp_agent_skills'] });
    stubCurrentUser({ privileges: [] });
    const transition = { abort: sinon.spy() };
    const route = this.owner.lookup('route:agents-skills/associate');
    route.beforeModel(transition);

    assert.ok(transition.abort.calledOnce, 'Transition is aborted');
    const postMessageArgs = postMessageStub.getCall(0).args[0];
    assert.ok(postMessageStub.calledOnce, 'Error flash message is shown');
    assert.strictEqual(postMessageArgs.action, 'close', 'Post message action should be close');
    assert.strictEqual(postMessageArgs.channel, 'userSkillsAssociate', 'Post message channel should be userSkillsList');
    assert.strictEqual(postMessageArgs.payload.actionType, 'REDIRECT_ON_ERROR', 'action type should be REDIRECT_ON_ERROR');
    assert.strictEqual(postMessageArgs.payload.redirectUrl, '/agents', 'redirectUrl should be /agents');
  });

  test('model returns agent record on success', async function (assert) {
    const agent = { id: 123, firstName: 'Test', lastName: 'Agent' };
    stubCurrentAccount({ temp_features: ['itsm_irp_agent_skills'] });
    stubCurrentUser({ privileges: ['view_agents'] });
    this.server.get('/api/_/agents/123', () => {
      return { agent };
    });

    const route = this.owner.lookup('route:agents-skills/associate');
    // stub params for index route params
    route.paramsFor = sinon.stub().withArgs('agents-skills').returns({ id: 123 });

    let result = await route.model();

    assert.equal(result.id, agent.id, 'Returns agent record with correct id');
  });
});
