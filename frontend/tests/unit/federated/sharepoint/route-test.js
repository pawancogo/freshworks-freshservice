import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import sinon from 'sinon';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import sharepointConnectors from 'freshservice/mirage/fixtures/sharepoint-connector'

const STUB_TRANSITION = {
  to: {queryParams: {auth: 'success'}}
}

const MOCK_API_ERROR = ()=>{
  return new Promise((resolve, reject) => {
    reject(new Error("Something went wrong"));
  });
}

const MOCK_API_ERROR_WITH_403 = () => {
  const error = new Error('sharepoint not found');
  error.errors = [{ message: 'sharepoint not found', status: "403" }];
  return Promise.reject(error);
}

const EMPTY_API_RESPONSE = ()=>{
  return new Promise((resolve) => {
    resolve(new Response(200, {}, {}));
  });
}

module('Unit | Route | federated/sharepoint', function(hooks) {
  setupTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.sandbox = sinon.createSandbox();
    this.store = this.owner.lookup('service:store');
    this.flashmessages = this.owner.lookup('service:flashMessages');
    this.server.loadFixtures('sharepoint-connectors');
    this.route = this.owner.lookup('route:federated/sharepoint'); 

    this.postMessageSpy = this.sandbox.spy();
    window.parent.postMessage = this.postMessageSpy;
  });

  hooks.afterEach(function () {
    this.sandbox.restore(); // Restore Sinon
  });

  test('it exists', function(assert) {
    assert.ok(this.route);
  });

  test('it should return expected federated search data', async function(assert) {
    let result = await this.route.model();
    assert.equal(result.id, sharepointConnectors[0].id, 'should return expected model data');
   });

  test('it should flash success message when auth is successful', async function(assert) {

    const successFlash = spyFlashMessage('success');
    this.route.afterModel({}, STUB_TRANSITION);
    assert.ok(successFlash.calledWith(this.intl.t('fs.federated.sharepoint.succesfully_authenticated_msg')), 'it should display auth success toast message');
   });

  test('it should flash error message when sharepoint-connectors api throw error', async function(assert) {
    const expectedMessage = this.intl.t('fs.errors.something_went_wrong');
    this.store.findAll=MOCK_API_ERROR;
    await this.route.model();

    assert.ok(this.postMessageSpy.calledOnce, 'postMessage should be called once');
    const postMessageArgs = this.postMessageSpy.firstCall.args[0];
    assert.equal(postMessageArgs.adminFlashes[0].message, expectedMessage), 'postMessage should be called with something went wrong message';
  });

  test('it should flash error message when no access for sharepoint-connectors', async function(assert) {
    this.store.findAll = MOCK_API_ERROR_WITH_403;
    const expectedMessage = this.intl.t('fs.marketplace.errors.sharepoint.feature_not_available');
    await this.route.model();

    assert.ok(this.postMessageSpy.calledOnce, 'postMessage should be called once');
    const postMessageArgs = this.postMessageSpy.firstCall.args[0];
    assert.equal(postMessageArgs.adminFlashes[0].message, expectedMessage), 'postMessage should be called with sharepoint feature not available message';	
  });

  test('it show danger toast when no connectors found', async function(assert) {
    const expectedMessage = this.intl.t('fs.errors.something_went_wrong');
    this.store.findAll=EMPTY_API_RESPONSE;
    await this.route.model();

    assert.ok(this.postMessageSpy.calledOnce, 'postMessage should be called once');
    const postMessageArgs = this.postMessageSpy.firstCall.args[0];
    assert.equal(postMessageArgs.adminFlashes[0].message, expectedMessage), 'postMessage should be called with something went worong message';
  });
});
