import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import {
  setupSinonSandbox,
  getSinonContext,
} from 'freshservice/tests/lib/sinon-context';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import settingsPageData from 'freshservice/mirage/fixtures/service_bot/settings-page';
import { A } from '@ember/array';
import ServicebotSettingsPage from 'freshservice/tests/pages/components/admin/servicebot/settings-page';
import DeleteConfirmationModal from 'freshservice/tests/pages/components/admin/servicebot/settings/delete-confirmation-modal';

function renderComponent() {
  return render(hbs`
    <Admin::Servicebot::SettingsPage
      @appName={{this.appName}}
      @title={{t 'fs.gchat.title'}}
      @model={{this.model}}
      @isFromInstallPage={{this.isSetup}}
      @installedWorkspaceId={{this.installedWorkspaceId}}
      @resetSetupParams={{this.resetSetupParams}}
    />
  `);
}

module('Integration | Component | admin/servicebot/gchat/settings-page', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    stubCurrentAccount({
      subscription: { subscription_plan: 'Enterprise' },
      isSingleWsMode: false,
      currentWorkspaceId: 1,
    });
    // Reuse base settings fixture and adapt for gchat
    this.model = A(settingsPageData).findBy('name', 'msteams');
    this.appName = 'gchat';
    this.isSetup = false;
    this.resetSetupParams = () => {};
    this.sinon = getSinonContext();
  });

  test('renders header and description for gchat', async function (assert) {
    await renderComponent();

    assert.equal(
      ServicebotSettingsPage.header.appName,
      this.intl.t('fs.gchat.title')
    );
    assert.equal(
      ServicebotSettingsPage.header.appDescription,
      this.intl.t('fs.gchat.app_description')
    );
    assert.ok(
      ServicebotSettingsPage.header.deleteBtn.isVisible,
      'delete button should be visible'
    );
  });

  test('does not show authorize banner for gchat even when auth_required', async function (assert) {
    this.model.auth_required = true;
    this.model.upgrade_available = true;

    await renderComponent();
    assert.notOk(
      ServicebotSettingsPage.header.authorizeBanner.isVisible,
      'reauth banner is not shown for gchat'
    );
  });

  test('uninstall gchat uses alias endpoint and shows success toast', async function (assert) {
    const successFlash = spyFlashMessage('success');

    // Stub uninstall endpoint to succeed
    this.server.delete('/api/_/gchat', () => {
      return {};
    });

    await renderComponent();
    await ServicebotSettingsPage.header.deleteBtn.click();
    assert.ok(
      DeleteConfirmationModal.isVisible,
      'delete confirmation modal visible'
    );

    // Spy fetch
    let fetchService = this.owner.lookup('service:fetch');
    let fetchSpy = this.sinon.spy(fetchService, 'request');
    await DeleteConfirmationModal.submitButton.click();

    const uninstallCall = fetchSpy
      .getCalls()
      .find((call) => call.args[0] && call.args[0].includes('/api/_/gchat') && call.args[1]?.method === 'DELETE');

    assert.ok(uninstallCall, 'DELETE /api/_/gchat was called');
    assert.ok(
      successFlash.calledWith(this.intl.t('fs.gchat.info.uninstall_app')),
      'shows gchat uninstall success toast'
    );
  });
});

