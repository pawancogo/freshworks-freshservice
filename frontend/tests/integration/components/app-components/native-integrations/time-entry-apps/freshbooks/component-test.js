import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { singularize } from 'ember-inflector';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubNativeService } from 'freshservice/tests/lib/stub-native-service';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { freshbookPage, freshbooksSelectors } from 'freshservice/tests/pages/components/app-components/module-native-integrations/freshbooks';

const freshBooksRenderer = {
  async renderComponent(store, currentUser) {
    this.timeEntryModel = store.createRecord('time-entry', {
      agentId: currentUser.userId,
      executedAt: new Date(),
      billable: true
    });
    this.ticketModuleId = 1,
    this.app = {
      appName: "freshbooks",
      displayName: "FreshBooks",
      config: {
        enable: true,
        checked: true
      },
      component: "app-components/native-integrations/time-entry-apps/freshbooks",
      image: "/a/assets/images/integrated-apps/time-entry-apps/freshbooks.svg"
    };
    await render(
      hbs`<AppComponents::NativeIntegrations::TimeEntryApps::Freshbooks
        @model={{this.model}}
        @moduleId={{this.ticketModuleId}}
        @actionType="add"
        @timeEntryModel={{this.timeEntryModel}}
        @checked={{true}}
        @enabled={{true}}
        @app={{this.app}}
      />`
    );
  }
};

const prepModuleProps = async (context, module, id) => {
  const modelName = singularize(module);
  const includeHash = { tickets: 'stats', problems: 'requester' };
  const model = await context.store.findRecord(modelName, id, { include: includeHash[module] });

  context.set('model', model);
  context.set('module', module);
};


module('Integration | Component | app-components | native-integrations | time-entry-apps | freshbooks', function (hooks) {
  setupRenderingTest(hooks);
  setupSinonSandbox(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    this.store = this.owner.lookup('service:store');
    this.currentUser = this.owner.lookup('service:current-user');
    this.server.loadFixtures('tickets');
    this.server.loadFixtures('users');
    this.server.loadFixtures('problems');
    stubCurrentAccount();
  });

  hooks.afterEach(function () {
    this.store.destroy();
    this.currentUser.destroy();
  });

  test('Freshbooks model has all fields', async function (assert) {
    stubNativeService(['freshbooks']);
    await prepModuleProps(this, 'tickets', 375);
    await freshBooksRenderer.renderComponent(this.store, this.currentUser)
    assert.ok(freshbookPage.freshbooksIsVisible, 'Freshbooks model is  present, as expected');
    assert.ok(freshbookPage.staffIsVisible, 'staff accordion is present, as expected');
    assert.ok(freshbookPage.clientIsVisible, 'client accordion is present, as expected');
    assert.ok(freshbookPage.projectIsVisible, 'project accordion is present, as expected');
    assert.ok(freshbookPage.serviceIsVisible, 'service accordion is present, as expected');
  });

  test('all fields are selectable', async function (assert) {
    stubNativeService(['freshbooks']);
    await prepModuleProps(this, 'tickets', 375);
    await freshBooksRenderer.renderComponent(this.store, this.currentUser);

    await freshbookPage.openStaffDropdown();
    await freshbookPage.selectStaffFromDropdown();
    assert.ok(freshbooksSelectors.selectedStaff, "Sweta Swarnakar");

    await freshbookPage.openClientDropdown();
    await freshbookPage.selectClientFromDropdown();
    assert.ok(freshbooksSelectors.selectedClient, "abcd (client client 1)");

    await freshbookPage.openProjectDropdown();
    await freshbookPage.selectProjectFromDropdown();
    assert.ok(freshbooksSelectors.selctedProject, "project 1");

    await freshbookPage.openTaskDropdown();
    await freshbookPage.selectTaskFromDropdown();
    assert.ok(freshbooksSelectors.selectedTask, "service 1");
  });  
})