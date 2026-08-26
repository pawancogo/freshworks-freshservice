import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Unit | Service | manage-skills', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    this.service = this.owner.lookup('service:manage-skills');
    this.sinon = getSinonContext();
  });

  test('manage-skills service exists', function(assert) {
    assert.ok(this.service);
  });

  test('fetchAgentSkills calls fetch service with correct URL and params', async function(assert) {
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves({});
    const params = { agentId: 123, skillId: 456 };
    const expectedUrl = 'skills/agent-skills?agentId=123&skillId=456';

    await this.service.fetchAgentSkills(params);

    assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
    assert.equal(fetchStub.firstCall.args[0], expectedUrl, 'fetch.request is called with correct URL');
  });

  test('fetchAgentSkills calls fetch service with empty params', async function(assert) {
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves({});
    const expectedUrl = 'skills/agent-skills?';

    await this.service.fetchAgentSkills();

    assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
    assert.equal(fetchStub.firstCall.args[0], expectedUrl, 'fetch.request is called with correct URL for empty params');
  });

  test('fetchAgentSkills calls fetch service with serach', async function(assert) {
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves({});
    const params = {
      agentId: 123,
      skillId: 456,
      searchTerm: 'javascript'
    };
    const expectedUrl = 'skills/agent-skills?agentId=123&skillId=456&searchTerm=javascript';

    await this.service.fetchAgentSkills(params);

    assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
    assert.equal(fetchStub.firstCall.args[0], expectedUrl, 'fetch.request is called with correct URL for complex params');
  });

  test('fetchAgentSkills returns the response from fetch service', async function(assert) {
    const expectedResponse = { skills: [{ id: 1, name: 'JavaScript' }] };
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves(expectedResponse);

    const result = await this.service.fetchAgentSkills({ agentId: 123 });

    assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
    assert.deepEqual(result, expectedResponse, 'fetchAgentSkills returns the expected response');
  });

  test('fetchAgentSkills handles fetch service errors', async function(assert) {
    assert.expect(2);
    const error = new Error('Network error');
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').rejects(error);

    try {
      await this.service.fetchAgentSkills({ agentId: 123 });
      assert.ok(false, 'Should have thrown an error');
    } catch (err) {
      assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
      assert.equal(err, error, 'Error is properly propagated');
    }
  });

  test('dissociateAgentSkills calls fetch service with correct URL and body', async function(assert) {
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves({ success: true });
    const agentId = 101;
    const skills = [{ id: 1 }, { id: 2 }];
    const expectedBody = {
      agent_skills: [
        { agent_id: agentId, skill_id: 1 },
        { agent_id: agentId, skill_id: 2 }
      ]
    };

    const result = await this.service.dissociateAgentSkills(agentId, skills);

    assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
    assert.equal(fetchStub.firstCall.args[0], 'skills/agent-skills/dissociate', 'fetch.request is called with correct URL');
    assert.deepEqual(fetchStub.firstCall.args[1].body, expectedBody, 'fetch.request is called with correct body');
    assert.deepEqual(result, { success: true }, 'dissociateAgentSkills returns the expected response');
  });

  test('updateAgentSkills calls fetch service with correct URL and body', async function(assert) {
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves({ updated: true });
    const agentId = 202;
    const skill = { agent_id: agentId, skill_id: 3, proficiency: 2, proficiency_updated_manually: true };

    const result = await this.service.updateAgentSkill(skill);

    assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
    assert.equal(fetchStub.firstCall.args[0], 'skills/agent-skills/update', 'fetch.request is called with correct URL');
    assert.deepEqual(fetchStub.firstCall.args[1].body, skill, 'fetch.request is called with correct body');
    assert.deepEqual(result, { updated: true }, 'updateAgentSkills returns the expected response');
  });

  test('dissociateAgentSkills handles fetch service errors', async function(assert) {
    assert.expect(2);
    const error = new Error('Dissociate error');
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').rejects(error);

    try {
      await this.service.dissociateAgentSkills(101, [{ id: 1 }]);
      assert.ok(false, 'Should have thrown an error');
    } catch (err) {
      assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
      assert.equal(err, error, 'Error is properly propagated');
    }
  });

  test('updateAgentSkills handles fetch service errors', async function(assert) {
    assert.expect(2);
    const error = new Error('Update error');
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').rejects(error);

    try {
      await this.service.updateAgentSkill({ agent_id: 202, skill_id: 3, proficiency: 2 });
      assert.ok(false, 'Should have thrown an error');
    } catch (err) {
      assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
      assert.equal(err, error, 'Error is properly propagated');
    }
  });

  test('enableAgentSkills calls fetch service with correct URL and body', async function(assert) {
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves({ enabled: true });
    const skills = [
      { agent_id: 101, skill_id: 1, enabled: true },
      { agent_id: 101, skill_id: 2, enabled: true }
    ];
    const expectedBody = {
      agent_skills: skills
    };

    const result = await this.service.enableAgentSkills(skills);

    assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
    assert.equal(fetchStub.firstCall.args[0], 'skills/agent-skills/enable', 'fetch.request is called with correct URL');
    assert.equal(fetchStub.firstCall.args[1].method, 'PUT', 'fetch.request is called with PUT method');
    assert.deepEqual(fetchStub.firstCall.args[1].body, expectedBody, 'fetch.request is called with correct body');
    assert.deepEqual(result, { enabled: true }, 'enableAgentSkills returns the expected response');
  });

  test('enableAgentSkills handles fetch service errors', async function(assert) {
    assert.expect(2);
    const error = new Error('Enable error');
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').rejects(error);

    try {
      await this.service.enableAgentSkills([{ agent_id: 101, skill_id: 1 }]);
      assert.ok(false, 'Should have thrown an error');
    } catch (err) {
      assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
      assert.equal(err, error, 'Error is properly propagated');
    }
  });

  test('disableAgentSkills calls fetch service with correct URL and body', async function(assert) {
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').resolves({ disabled: true });
    const skills = [
      { agent_id: 101, skill_id: 1, enabled: false },
      { agent_id: 101, skill_id: 2, enabled: false }
    ];
    const expectedBody = {
      agent_skills: skills
    };

    const result = await this.service.disableAgentSkills(skills);

    assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
    assert.equal(fetchStub.firstCall.args[0], 'skills/agent-skills/disable', 'fetch.request is called with correct URL');
    assert.equal(fetchStub.firstCall.args[1].method, 'PUT', 'fetch.request is called with PUT method');
    assert.deepEqual(fetchStub.firstCall.args[1].body, expectedBody, 'fetch.request is called with correct body');
    assert.deepEqual(result, { disabled: true }, 'disableAgentSkills returns the expected response');
  });

  test('disableAgentSkills handles fetch service errors', async function(assert) {
    assert.expect(2);
    const error = new Error('Disable error');
    const fetchStub = this.sinon.stub(this.service.fetch, 'request').rejects(error);

    try {
      await this.service.disableAgentSkills([{ agent_id: 101, skill_id: 1 }]);
      assert.ok(false, 'Should have thrown an error');
    } catch (err) {
      assert.ok(fetchStub.calledOnce, 'fetch.request is called once');
      assert.equal(err, error, 'Error is properly propagated');
    }
  });
});
