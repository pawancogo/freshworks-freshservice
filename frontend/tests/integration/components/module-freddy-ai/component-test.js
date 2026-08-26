import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import sinon from 'sinon';
import { render } from '@ember/test-helpers';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';
import Service from '@ember/service';
import { setupRenderingTest } from 'ember-qunit';
import { MFEController } from 'freshservice/constants/mfe-controller';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { resolve } from 'rsvp';
import freddyAi from '../../../pages/components/module-freddy-ai/freddy-ai';
import { timeZoneMap } from 'freshservice/constants/date-time';

const REGISTRY_URL = 'https://freddyai-staging.freddybot.com';
const TOKEN_ID = '1234567890';
const AVATAR_URL = 'xyz';
const AGENT_NAME = 'Name';
const AGENT_EMAIL = 'agent@email.com';
const AGENT_TIMEZONE = 'Chennai';
const API_NAMESPACE = 'freshservice/freddy';
const LOCALE = 'fr';
const ACCOUNT_NAME = 'freshservice';
const ACCOUNT_STATUS = 'trial';
const ACCOUNT_REGION = 'us-east-1';

class STUB_SINON_FETCH_ANALYTICS extends Service {
  request() {
    return resolve({ token: TOKEN_ID });
  }
}

const STUB_USER = {
  privileges: ['freddy_insights', 'ai_freddy_insights'],
  avatarUrl: AVATAR_URL,
  userName: AGENT_NAME,
  userEmail: AGENT_EMAIL,
  userTimezone: AGENT_TIMEZONE,
  apiNamespace: API_NAMESPACE,
  language: LOCALE
};

const STUB_ACCOUNT = {
  freddyAiKeys: { registry_url: REGISTRY_URL },
  skipFreddyAddonCheck: true,
  hasFreddyInsightFeatureEnabled: true
};

const STUB_USER_WITHOUT_PERMISSIONS = {
  privileges: []
};

const STUB_ACCOUNT_WITHOUT_PERMISSIONS = {
  freddyAiKeys: { registry_url: REGISTRY_URL },
  skipFreddyAddonCheck: false,
  hasFreddyInsightFeatureEnabled: false
};

const STUB_ACCOUNT_WITH_FREDDY_INSIGHTS_PERMISSIONS = {
  freddyAiKeys: { registry_url: REGISTRY_URL },
  hasFreddyInsightsEnabled: true,
  hasFreddyConfig: () => true,
  subscription: {
    state: ACCOUNT_STATUS
  },
  shardRegion: ACCOUNT_REGION
}

module('Integration | Component | module-freddy-ai', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupSinonSandbox(hooks);

  hooks.beforeEach(function() {
    this.owner.register('service:fetch', STUB_SINON_FETCH_ANALYTICS);
    let fetchService = this.owner.lookup('service:fetch');
    let sinon = getSinonContext();
    this.spy = sinon.spy(fetchService, 'request');
  });

  test('registry url is set', async function(assert) {
    assert.expect(1);
    stubCurrentUser(STUB_USER);
    stubCurrentAccount(STUB_ACCOUNT);
    
    await render(hbs`<ModuleFreddyAi />`);

    assert.equal(freddyAi.registryUrl, REGISTRY_URL, 'Expected registry URL prop is set')
  })

  test('should fetch analytics token if permissions present', async function(assert) {
    assert.expect(2);
    stubCurrentUser(STUB_USER);
    stubCurrentAccount(STUB_ACCOUNT);
    
    await render(hbs`<ModuleFreddyAi />`);

    const appProps = JSON.parse(freddyAi.appProps);

    assert.ok(this.spy.calledOnce, 'Analytics fetch request is made');
    assert.true(appProps.isInsightsVisible, 'Insights visible true is passed to mfe app');
  });

  test('should not fetch analytics token if permissions not present', async function(assert) {
    assert.expect(2);
    stubCurrentUser(STUB_USER_WITHOUT_PERMISSIONS);
    stubCurrentAccount(STUB_ACCOUNT_WITHOUT_PERMISSIONS);

    await render(hbs`<ModuleFreddyAi />`);

    const appProps = JSON.parse(freddyAi.appProps);

    assert.ok(this.spy.notCalled, 'Analytics fetch request is not made');
    assert.false(appProps.isInsightsVisible, 'Insights visible false is passed to mfe app');
  });

  test('app constants should be passed correctly', async function(assert) {
    assert.expect(7);
    stubCurrentUser(STUB_USER);
    stubCurrentAccount(STUB_ACCOUNT);

    await render(hbs`<ModuleFreddyAi />`);

    const appProps = JSON.parse(freddyAi.appProps);
    
    assert.equal(appProps.agentEmail, AGENT_EMAIL, 'Expected agent email prop is sent to mfe app');
    assert.equal(appProps.agentName, AGENT_NAME, 'Expected agent name prop is sent to mfe app');
    assert.equal(appProps.agentTimezone, timeZoneMap[AGENT_TIMEZONE], 'Expected agent timezone prop is sent to mfe app');
    assert.equal(appProps.apiNamespace, API_NAMESPACE, 'Expected api namespace prop is sent to mfe app');
    assert.equal(appProps.customHeaders['x-auth-token'], TOKEN_ID, 'Expected auth token is fetched from stubbed request and set');
    assert.equal(appProps.locale, LOCALE, 'Expected locale prop is sent to mfe app');
    assert.true(appProps.sidebar, 'Sidebar is set to true by default');
  });

  test('Insights parms should not be passed correctly when freddy insight popup flag is disabled', async function(assert) {
    assert.expect(2);
    stubCurrentAccount({
      ...STUB_ACCOUNT,
      hasFreddyConfig: (key) => key === 'freddy_insights_popup_enabled'
    });

    await render(hbs`<ModuleFreddyAi />`);

    const appProps = JSON.parse(freddyAi.appProps);
    assert.notOk(appProps.insightsOnboarding.hasInsightsAdminAccess, 'hasInsightsAdminAccess prop is not sent to mfe app');
    assert.notOk(appProps.insightsOnboarding.isInsightsActivated, 'isInsightsActivated prop is not sent to mfe app');
  });


  test('hasInsightsAdminAccess and isInsightsActivated are true in appProps', async function(assert) {
    assert.expect(2);
    stubCurrentAccount({
      ...STUB_ACCOUNT,
      hasFreddyInsightsEnabled: true,
      hasFreddyConfig: (key) => ({
        'freddy_insights_popup_enabled': true,
        'insights_admin_access': true
      }[key] ?? false)
    });

    await render(hbs`<ModuleFreddyAi />`);

    const appProps = JSON.parse(freddyAi.appProps);
    assert.true(appProps.insightsOnboarding.hasInsightsAdminAccess, 'Admin access flag is true');
    assert.true(appProps.insightsOnboarding.isInsightsActivated, 'Insights activated flag is true');
  });

  test('hasInsightsAdminAccess and isInsightsActivated are false when the flags are false', async function(assert) {
    assert.expect(2);
    stubCurrentAccount({
      ...STUB_ACCOUNT_WITHOUT_PERMISSIONS,
      hasFreddyInsightsEnabled: false,
      hasFreddyConfig: (key) => key === 'freddy_insights_popup_enabled'
    });

    await render(hbs`<ModuleFreddyAi />`);

    const appProps = JSON.parse(freddyAi.appProps);
    assert.false(appProps.insightsOnboarding.hasInsightsAdminAccess, 'Admin access flag is false');
    assert.false(appProps.insightsOnboarding.isInsightsActivated, 'Insights activated flag is false');
  });

   test('Account info should be passed correctly when freddy insight flag is enabled', async function(assert) {
    stubCurrentUser(STUB_USER);
    stubCurrentAccount(STUB_ACCOUNT_WITH_FREDDY_INSIGHTS_PERMISSIONS);

    await render(hbs`<ModuleFreddyAi />`);

    const appProps = JSON.parse(freddyAi.appProps);
    assert.equal(appProps.accountInfo.product, ACCOUNT_NAME, 'Should sent account name prop to app');
    assert.equal(appProps.accountInfo.region, ACCOUNT_REGION, 'Should sent account region prop to app');
    assert.equal(appProps.accountInfo.status, ACCOUNT_STATUS, 'Should sent account name prop to app');
    assert.true(appProps.isInsightsFilterVisible, 'Should sent insights filter prop to app');
    assert.true(appProps.insightsWithNewLayout, 'Should sent insights with new layout prop to app');
    assert.true(appProps.insightsEnablementTime, 'Should sent insights enablement time prop to app');
   }),

  test('publishInsightFilters should subscribe and publish correctly', async function(assert) {
    stubCurrentUser(STUB_USER);
    stubCurrentAccount({
      ...STUB_ACCOUNT,
      hasFreddyConfig: () => true
    });
    
    const subscribeStub = sinon.stub();
    const publishStub = sinon.stub();
    const mfeNamespaceStub = sinon.stub(MFEController, 'namespace').returns({
      subscribe: subscribeStub,
      publish: publishStub
    });
    
    await render(hbs`<ModuleFreddyAi />`);
    
    assert.ok(subscribeStub.calledWith('from_child_react'), 'Subscribes to the correct event');
    
    const subscribeCallback = subscribeStub.getCall(0).args[1];
    subscribeCallback();

    assert.ok(publishStub.calledOnce, 'Publish method was called');
    
    const publishArgs = publishStub.getCall(0).args[0];
    assert.deepEqual(
      publishArgs.action,
      {
        type: 'SET_INSIGHTS_FILTER',
        sender: 'reactMFE1'
      },
      'Publishes with the correct action type and sender'
    );

    mfeNamespaceStub.restore();
  });

  test('should pass isInsightsSettingsEnabled from currentUser to appProps', async function(assert) {
    assert.expect(1);

    stubCurrentUser({ ...STUB_USER, isInsightsSettingsEnabled: true });
    stubCurrentAccount(STUB_ACCOUNT);

    await render(hbs`<ModuleFreddyAi />`);

    const appProps = JSON.parse(freddyAi.appProps);
    assert.true(appProps.isInsightsSettingsEnabled, 'Expected isInsightsSettingsEnabled is set to true in appProps');
  });
})
