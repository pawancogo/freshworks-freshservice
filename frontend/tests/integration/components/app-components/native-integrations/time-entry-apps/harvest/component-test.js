import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, fillIn } from '@ember/test-helpers';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { singularize } from 'ember-inflector';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubNativeService } from 'freshservice/tests/lib/stub-native-service';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { harvestPage, harvestSelectors } from 'freshservice/tests/pages/components/app-components/module-native-integrations/harvest';
import { setup } from 'qunit-dom';

const prepModuleProps = async (context, module, id) => {
  const modelName = singularize(module);
  const includeHash = { tickets: 'stats', problems: 'requester' };
  const model = await context.store.findRecord(modelName, id, { include: includeHash[module] });

  context.set('model', model);
  context.set('module', module);
};

module('Integration | Component | app-components | native-integrations | time-entry-apps | harvest', function (hooks) {
  setupRenderingTest(hooks);
  setupSinonSandbox(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);
  setup(hooks);

  hooks.beforeEach(async function () {
    this.store = this.owner.lookup('service:store');
    this.currentUser = this.owner.lookup('service:current-user');
    this.server.loadFixtures('tickets');
    this.server.loadFixtures('users');
    this.server.loadFixtures('problems');
    stubCurrentAccount();
    stubNativeService(['harvest']);
    await prepModuleProps(this, 'tickets', 375);

    this.timeEntryModel = this.store.createRecord('time-entry', {
      id: 12,
      agentId: this.currentUser.userId,
      executedAt: new Date(),
      billable: true
    });

    this.ticketModuleId = 1,
      this.app = {
        appName: 'harvest',
        displayName: 'Harvest',
        config: {
          enable: true,
          checked: true
        },
        component: 'app-components/native-integrations/time-entry-apps/harvest',
        image: '/a/assets/images/integrated-apps/time-entry-apps/harvest.svg'
      };

    await render(
      hbs`<AppComponents::NativeIntegrations::TimeEntryApps::Harvest
        @model={{this.model}}
        @moduleId={{this.ticketModuleId}}
        @actionType="add"
        @timeEntryModel={{this.timeEntryModel}}
        @checked={{this.app.config.checked}}
        @enabled={{this.app.config.enable}}
        @app={{this.app}}
      />`
    );
  });
  hooks.afterEach(function () {
    this.store.destroy();
    this.currentUser.destroy();
  });

  test('harvest model has all fields', async function (assert) {

    assert.ok(harvestPage.clientIsVisible, 'client accordion is present, as expected');
    assert.ok(harvestPage.projectIsVisible, 'project accordion is present, as expected');
    assert.ok(harvestPage.taskIsVisible, 'task accordion is present, as expected');
  });

  test('all fields are selectable', async function (assert) {

    await harvestPage.openClientDropdown();
    await harvestPage.selectClientFromDropdown();
    assert.ok(harvestSelectors.selectedClient, "client 1");

    await harvestPage.openProjectDropdown();
    await harvestPage.selectProjectFromDropdown();
    assert.ok(harvestSelectors.selectedProject, "project 1")

    await harvestPage.openTaskDropdown();
    await harvestPage.selectTaskFromDropdown();
    assert.ok(harvestSelectors.selectedTask, "new ember task")
  });

  test('logIn with different user', async function (assert) {
    await harvestPage.openClientDropdown();
    await harvestPage.selectClientFromDropdown();

    await harvestPage.openLoginView();
    await fillIn(harvestSelectors.UserNameField, 'sample@gmail.com');
    await fillIn(harvestSelectors.PasswordField, 'test1234');

    await harvestPage.login();
    assert.ok(harvestSelectors.selectedClient, "Example Client");
    assert.ok(harvestSelectors.selectedProject, "project 1");
    assert.ok(harvestSelectors.selectedTask, "Business Development");
  });

  test('logIn with different user error one', async function (assert) {
    await harvestPage.openClientDropdown();
    await harvestPage.selectClientFromDropdown();

    await harvestPage.openLoginView();
    await fillIn(harvestSelectors.UserNameField, 'sample@gmail.com');
    await fillIn(harvestSelectors.PasswordField, 'test1234');

    let failureToastrSpy = spyFlashMessage('danger');
    let EXPECTED_TOASTR_MSG = this.intl.t('fs.integrations.time_entry_apps.harvest.login_error');
    this.server.post('/api/_/http_request_proxy/fetch', (schema, request) => {
      let req = JSON.parse(request.requestBody);
      const restUrl = req.rest_url;
      if (req.app_name === 'harvest' && restUrl === 'daily') {
        return {
          "text": "{\"message\":\"Authentication failed for API request.\"}",
          "content_type": "application/json",
          "status": 401
        };
      }
    });
    await harvestPage.login();
    assert.ok(failureToastrSpy.calledOnceWithExactly(EXPECTED_TOASTR_MSG), 'Expected failure toastr is shown, on API failure');
  });

  test('logIn with different user error case with error two', async function (assert) {
    await harvestPage.openClientDropdown();
    await harvestPage.selectClientFromDropdown();

    await harvestPage.openLoginView();
    await fillIn(harvestSelectors.UserNameField, 'sample@gmail.com');
    await fillIn(harvestSelectors.PasswordField, 'test1234');

    this.server.post('/api/_/http_request_proxy/fetch', (schema, request) => {
      let req = JSON.parse(request.requestBody);
      const restUrl = req.rest_url;
      if (req.app_name === 'harvest' && restUrl === 'daily') {
        return {
          "text": "{\"message\":\"You do not have permission to access this resource.\"}",
          "content_type": "application/json",
          "status": 403
        };
      }
    });
    await harvestPage.login();
    assert.ok(harvestPage.clientIsVisible, 'client accordion is present, as expected');
  });
})