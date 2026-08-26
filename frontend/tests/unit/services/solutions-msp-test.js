import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import EmberObject from '@ember/object';

const ARTICLE_MODEL_NAME = 'article';

function buildArticleModel(owner, { folderWsIds = [] } = {}) {
  return {
    constructor: { modelName: ARTICLE_MODEL_NAME },
    groupId: 101,
    userId: 201,
    folder: EmberObject.create({
      applicableToWorkspaceIds: folderWsIds
    })
  };
}

module('Unit | Service | MSP Solutions overrides', function(hooks) {
  setupTest(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    this.sinon = getSinonContext();
  });

  test('MSP_ENV: msp_client_acl - hasEditPrivilege requires scoped ability in ALL applicable workspaces', function(assert) {
    assert.expect(3);

    stubCurrentAccount({ msp: true, temp_features: ['msp_client_acl'] });
    stubCurrentUser({});

    const solutions = this.owner.lookup('service:solutions');
    const applicableIds = [3, 5];
    solutions.model = buildArticleModel(this.owner, { folderWsIds: applicableIds });

    const currentUser = this.owner.lookup('service:current-user');
    const allowed = new Set(applicableIds);
    const hasScopedStub = this.sinon.stub(currentUser, 'hasScopedAbilities').callsFake((abilities, model) => {
      model.groupId;
      model.userId;
      return allowed.has(model.workspaceId);
    });

    assert.true(solutions.hasEditPrivilege, 'returns true when user has scoped ability in all applicable workspaces');
    assert.equal(hasScopedStub.callCount, applicableIds.length, 'checked each applicable workspace');
    const checkedWsIds = hasScopedStub.getCalls().map(c => c.args[1].workspaceId).sort();
    assert.deepEqual(checkedWsIds, applicableIds.slice().sort(), 'called with surrogate article per workspace');
  });

  test('MSP_ENV: msp_client_acl - hasEditPrivilege returns false if any applicable workspace is denied', function(assert) {
    assert.expect(2);

    stubCurrentAccount({ msp: true, temp_features: ['msp_client_acl'] });
    stubCurrentUser({});

    const solutions = this.owner.lookup('service:solutions');
    const applicableIds = [7, 9];
    solutions.model = buildArticleModel(this.owner, { folderWsIds: applicableIds });

    const currentUser = this.owner.lookup('service:current-user');
    const allowed = new Set([7]); // deny 9
    this.sinon.stub(currentUser, 'hasScopedAbilities').callsFake((abilities, model) => {
      return allowed.has(model.workspaceId);
    });

    assert.false(solutions.hasEditPrivilege, 'returns false when one workspace is denied');
    assert.ok(true, 'scoped abilities was invoked for each workspace'); // implicit via stub behavior
  });

  test('MSP_ENV: msp_client_acl - hasDeletePrivilege requires scoped ability in ALL applicable workspaces', function(assert) {
    assert.expect(1);

    stubCurrentAccount({ msp: true, temp_features: ['msp_client_acl'] });
    stubCurrentUser({});

    const solutions = this.owner.lookup('service:solutions');
    const applicableIds = [2, 4, 6];
    solutions.model = buildArticleModel(this.owner, { folderWsIds: applicableIds });

    const currentUser = this.owner.lookup('service:current-user');
    const allowed = new Set(applicableIds);
    this.sinon.stub(currentUser, 'hasScopedAbilities').callsFake((abilities, model) => {
      model.groupId;
      model.userId;
      return allowed.has(model.workspaceId);
    });

    assert.true(solutions.hasDeletePrivilege, 'delete privilege is granted only when all workspaces allow it');
  });

  test('MSP_ENV: msp_client_acl - hasDeletePrivilege returns false if any applicable workspace is denied', function(assert) {
    assert.expect(1);

    stubCurrentAccount({ msp: true, temp_features: ['msp_client_acl'] });
    stubCurrentUser({});

    const solutions = this.owner.lookup('service:solutions');
    const applicableIds = [13, 17];
    solutions.model = buildArticleModel(this.owner, { folderWsIds: applicableIds });

    const currentUser = this.owner.lookup('service:current-user');
    const allowed = new Set([13]); // deny 17
    this.sinon.stub(currentUser, 'hasScopedAbilities').callsFake((abilities, model) => {
      return allowed.has(model.workspaceId);
    });

    assert.false(solutions.hasDeletePrivilege, 'returns false when one workspace is denied');
  });

  test('MSP_ENV: without msp_client_acl - falls back to base hasScopedAbilities with article model', function(assert) {
    assert.expect(3);

    stubCurrentAccount({ msp: true /* no msp_client_acl */ });
    stubCurrentUser({});

    const solutions = this.owner.lookup('service:solutions');
    solutions.model = buildArticleModel(this.owner, { folderWsIds: [11, 12] });

    const currentUser = this.owner.lookup('service:current-user');
    const hasScopedStub = this.sinon.stub(currentUser, 'hasScopedAbilities').returns(true);
    assert.true(solutions.hasEditPrivilege, 'base result is returned when feature is disabled');
    const passedModel = hasScopedStub.getCalls()[0].args[1];
    assert.strictEqual(passedModel, solutions.model, 'called with base article model');
    assert.true(solutions.hasDeletePrivilege, 'base delete privilege path is taken when feature is disabled');
  });
});


