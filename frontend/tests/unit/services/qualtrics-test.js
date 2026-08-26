import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';

const TEST_ACCOUNT = {
  accountData: {
    qualtrics: {
      script_url: 'https://www.qualtrics.com/api/v3/survey/1234567890',
      qualtrics_container_id: 'qualtricsjs'
    }
  }
};
const TEST_USER = {
  showNPSSurvey: true
};

module('Unit | Service | qualtrics', function(hooks) {
  setupTest(hooks);
  setupMirage(hooks);
	setupSinonSandbox(hooks);

  hooks.beforeEach(function () {
    this.service = this.owner.lookup('service:qualtrics');
  });

  test('Qualtrics div is added to the body if it does not exist', async function (assert) {
    stubCurrentAccount(TEST_ACCOUNT);
    stubCurrentUser(TEST_USER);
    window.QSI = {
      API: {
        load: () => {},
        run: () => {},
        Events: {}
      }
    };
    let el = document.getElementById('qualtricsjs');
    assert.notOk(el, "Div with id 'qualtricsjs' should not exist");
    await this.service.show();
    el = document.getElementById('qualtricsjs');
    await assert.ok(el, "div with id 'qualtricsjs' should exist");
    el.remove();
    delete window.QSI;
    // Clean up DOM so subsequent tests start with no qualtricsjs div
    const divToRemove = document.getElementById('qualtricsjs');
    if (divToRemove) {
      divToRemove.parentNode.removeChild(divToRemove);
    }
  });

  test('check if privilege is set correcrtly', function (assert) {
    stubCurrentAccount(TEST_ACCOUNT);
    stubCurrentUser(TEST_USER);
    let user = this.server.create('user');
    let privilege = this.service.getPrivilege(user, ['account admin']);
    assert.strictEqual(privilege, 'Account Admin', "privilege should be 'Admin'");
    user.isPlayGod = true;
    privilege = this.service.getPrivilege(user);
    assert.strictEqual(privilege, 'Admin', "privilege should be 'Agent'");
  });

  test('check if qualtrics is not shown if user does not have showNPSSurvey privilege', async function (assert) {
    stubCurrentAccount(TEST_ACCOUNT);
    stubCurrentUser({ showNPSSurvey: false });
    let el = document.getElementById('qualtricsjs');
    assert.notOk(el, "Div with id 'qualtricsjs' should not exist");
    await this.service.show();
    el = document.getElementById('qualtricsjs');
    assert.notOk(el, "div with id 'qualtricsjs' should not exist");
  });

  test('check if qualtrics is not shown if account id is null', async function (assert) {
    stubCurrentAccount({ id: null, ...TEST_ACCOUNT });
    stubCurrentUser(TEST_USER);
    let el = document.getElementById('qualtricsjs');
    assert.notOk(el, "Div with id 'qualtricsjs' should not exist");
    await this.service.show();
    el = document.getElementById('qualtricsjs');
    assert.notOk(el, "div with id 'qualtricsjs' should not exist");
  });

  test('check if qualtrics is not shown if account does not have qualtrics config', async function (assert) {
    stubCurrentAccount();
    stubCurrentUser();
    let el = document.getElementById('qualtricsjs');
    assert.notOk(el, "Div with id 'qualtricsjs' should not exist");
    await this.service.show();
    el = document.getElementById('qualtricsjs');
    assert.notOk(el, "div with id 'qualtricsjs' should not exist");
  });

  test('check if qualtrics is not shown if script url is not present', async function (assert) {
    const CURRENT_TEST_ACCOUNT = {
      accountData: {
        qualtrics: {
          script_url: null,
          qualtrics_container_id: 'qualtricsjs'
        }
      }
    };
    stubCurrentAccount(CURRENT_TEST_ACCOUNT);
    stubCurrentUser(TEST_USER);
    let el = document.getElementById('qualtricsjs');
    assert.notOk(el, "Div with id 'qualtricsjs' should not exist");
    await this.service.show();
    el = document.getElementById('qualtricsjs');
    assert.notOk(el, "div with id 'qualtricsjs' should not exist");
  });

  test('sets productDisplayName to MSP when account.msp is true', function (assert) {
    stubCurrentAccount({ id: 1, msp: true, ...TEST_ACCOUNT });
    stubCurrentUser(TEST_USER);
    this.service.qualtricsInitialized = false;
    window.QSI = {};
    this.service.show();
    assert.strictEqual(window.QSI.config.product, 'Freshservice for MSPs');
    assert.ok(
      window.QSI.config.externalReference.includes('Freshservice for MSPs'),
      'externalReference should include MSP product display name'
    );
  });

  test('sets productDisplayName to ESM when account.msp is false and account.isEsmCloudType is true', function (assert) {
    stubCurrentAccount({ id: 1, msp: false, isEsmCloudType: true, ...TEST_ACCOUNT });
    stubCurrentUser(TEST_USER);
    this.service.qualtricsInitialized = false;
    window.QSI = {};
    this.service.show();
    assert.strictEqual(window.QSI.config.product, 'Freshservice for Business Teams');
    assert.ok(
      window.QSI.config.externalReference.includes('Freshservice for Business Teams'),
      'externalReference should include ESM product display name'
    );
  });

  test('sets productDisplayName to ITSM when account.msp is false and account.isEsmCloudType is false', function (assert) {
    stubCurrentAccount({ id: 1, msp: false, isEsmCloudType: false, ...TEST_ACCOUNT });
    stubCurrentUser(TEST_USER);
    this.service.qualtricsInitialized = false;
    window.QSI = {};
    this.service.show();
    assert.strictEqual(window.QSI.config.product, 'Freshservice');
    assert.ok(
      window.QSI.config.externalReference.includes('Freshservice'),
      'externalReference should include ITSM product display name'
    );
  });
});
