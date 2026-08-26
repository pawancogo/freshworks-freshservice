import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import DkimPage from 'freshservice/tests/pages/components/admin/email/dkim';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import DKIM_CONFIGS_FIXTURES from 'freshservice/mirage/fixtures/dkim-configs';
import { RECORDS } from 'freshservice/mirage/endpoints/roles';
import workspaceListData from "freshservice/mirage/fixtures/workspaces/list";
import breadCrumb from 'freshservice/tests/pages/components/ui-components/workspace/breadcrumb';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const MOCK_DATA = {
  dkim_record: {
    type: 'CNAME',
    host: 'fs_domainkey.fs.com',
    value: 'w16.domainkey.email-stag.com',
    verified: false,
  },
  spfmx_record: {
    type: 'CNAME',
    host: 'fs1_domainkey.fs.com',
    value: 'spfmx.domainkey.email-stag.com',
    verified: false,
  },
};

const ESM_TEST_ACCOUNT = {
    subscription: {
        subscription_plan: 'Enterprise'
    },
	isMultiWorkspaceMode: true,
	currentWorkspaceId: 1
};

module('Integration | Component | admin | email | dkim', function (hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(async function () {
    setProperties(this, {
      store: this.owner.lookup('service:store'),
      sinon: getSinonContext(),
    });

    this.server.loadFixtures('dkim-configs');
    stubCurrentAccount({
        ...ESM_TEST_ACCOUNT,
        currentWorkspaceId: 1,
        hasOrIsOldSandboxAccount: false
    });
  });

  test('Should render dkim template properly', async function (assert) {
    await render(hbs`<Admin::Email::Dkim />`);

    assert.equal(DkimPage.title, this.intl.t('fs.module_admin.email.configs.dkim.authentication'), "Page title should match");
    assert.equal(DkimPage.subtitle, this.intl.t('fs.module_admin.email.configs.dkim.help_text'), "Page subtitle should match");
    assert.equal(DkimPage.dkimConfigs.length, DKIM_CONFIGS_FIXTURES.length, "Config list count should match");
    assert.equal(DkimPage.dkimConfigs[0].emailDomain, DKIM_CONFIGS_FIXTURES[0].email_domain, "Email domain for 1st item should match");
    assert.ok(DkimPage.dkimConfigs[0].isGetStartedVisible, "Get started button was visible for 1st config item");
    assert.equal(DkimPage.dkimConfigs[1].emailDomain, DKIM_CONFIGS_FIXTURES[1].email_domain, "Email domain for 2nd item should match");
    assert.equal(
      DkimPage.dkimConfigs[1].status,
      DKIM_CONFIGS_FIXTURES[1].status === 1 ?
        this.intl.t('fs.module_admin.email.configs.dkim.unverified') : this.intl.t('fs.module_admin.email.configs.dkim.verified'),
      "Status value should match for 2nd config item"
    );
  });

  test('Should get config details on 2nd config accordion title click', async function (assert) {
    await render(hbs`<Admin::Email::Dkim />`);

    const secondDkimConfig = DkimPage.dkimConfigs[1];
    await secondDkimConfig.toggleAccordion();

    assert.ok(secondDkimConfig.isRemoveRecordBtnVisible, "Remove button for 2nd config item was visible");
    assert.ok(secondDkimConfig.isVerifyRecordBtnVisible, "Verify button for 2nd config item was visible");

    const cells = secondDkimConfig.records[0].cells;
    assert.equal(cells[0].text, MOCK_DATA.dkim_record.type, "First record type should match");
    assert.equal(cells[1].text, MOCK_DATA.dkim_record.host, "First record host should match");
    assert.equal(cells[2].text, MOCK_DATA.dkim_record.value, "First record value should match");
    assert.equal(cells[3].isVerified, MOCK_DATA.dkim_record.verified, "First record verification status should match");
  });

  test('Should create dkimConfig on get started click', async function (assert) {
    await render(hbs`<Admin::Email::Dkim />`);

    const firstDkimConfig = DkimPage.dkimConfigs[0];
    await firstDkimConfig.clickGetStarted();

    assert.ok(firstDkimConfig.isAccordion, "Item was changed to accordion element");
    assert.ok(firstDkimConfig.isAccordionExpanded, "Accordion element was expanded");
    assert.equal(
      firstDkimConfig.status,
      this.intl.t('fs.module_admin.email.configs.dkim.verified'),
      "Status value should match for 2nd config item"
    );
    assert.ok(firstDkimConfig.records[0].cells[3].isVerified, "First record was verified");
  });

  test('Should be able to verify a dkim config item', async function (assert) {
    await render(hbs`<Admin::Email::Dkim />`);

    const secondDkimConfig = DkimPage.dkimConfigs[1];
    await secondDkimConfig.toggleAccordion();
    await secondDkimConfig.verifyRecords();

    assert.ok(secondDkimConfig.records[0].cells[3].isVerified, "First record status was changed to verified");
    await secondDkimConfig.toggleAccordion();
    assert.equal(
      secondDkimConfig.status,
      this.intl.t('fs.module_admin.email.configs.dkim.verified'),
      "second config item status was changed to verified"
    );
  });

  test('Should show verification unsuccessful banner, if unable to verify a dkim config item record', async function (assert) {
    this.server.put('/api/_/dkim-configs/:id/verify', (schema, request) => {
      const baseConfig = DKIM_CONFIGS_FIXTURES.find(({ id }) => id === +request.params.id);
      return {
        ...baseConfig,
        status: 1,
        dkim_config: {
          dkim: [{
            ...RECORDS.dkim_record,
            verified: false,
          }],
          spfmx: {
            ...RECORDS.spfmx_record,
            verified: false,
          },
        },
      }
    });
    await render(hbs`<Admin::Email::Dkim />`);

    const secondDkimConfig = DkimPage.dkimConfigs[1];
    await secondDkimConfig.toggleAccordion();
    await secondDkimConfig.verifyRecords();

    assert.ok(secondDkimConfig.isVerificationUnsuccessfulBannerVisible, "Verification unsuccessful banner was visible");
  });

  test('Should show error flash if verify dkim config item api fails', async function (assert) {
    const errorFlash = spyFlashMessage('danger');
    this.server.put('/api/_/dkim-configs/:id/verify', {}, 500)
    await render(hbs`<Admin::Email::Dkim />`);

    const secondDkimConfig = DkimPage.dkimConfigs[1];
    await secondDkimConfig.toggleAccordion();
    await secondDkimConfig.verifyRecords();

    assert.ok(errorFlash.calledOnce);
  });

  test('Should be able to remove a dkim config records', async function (assert) {
    await render(hbs`<Admin::Email::Dkim />`);

    const secondDkimConfig = DkimPage.dkimConfigs[1];
    await secondDkimConfig.toggleAccordion();
    await secondDkimConfig.removeRecords();

    assert.ok(secondDkimConfig.removeRecordsConfirmationModal.isVisible, "Remove records Confirmation modal was visible");
    await secondDkimConfig.removeRecordsConfirmationModal.confirm();

    assert.notOk(secondDkimConfig.isAccordion, "config item was changed to non-accordion item");
    assert.ok(secondDkimConfig.isGetStartedVisible, "Get started button was visible");
  });

  test('Should show error flash if remove dkim records api fails', async function (assert) {
    const errorFlash = spyFlashMessage('danger');
    this.server.delete('/api/_/dkim-configs/:id', {}, 500);
    await render(hbs`<Admin::Email::Dkim />`);

    const secondDkimConfig = DkimPage.dkimConfigs[1];
    await secondDkimConfig.toggleAccordion();
    await secondDkimConfig.removeRecords();
    await secondDkimConfig.removeRecordsConfirmationModal.confirm();

    assert.ok(errorFlash.calledOnce);
  });

  test('Should show error flash if fetch dkim configs api fails', async function (assert) {
    const errorFlash = spyFlashMessage('danger');
    this.server.get('/api/_/dkim-configs', {}, 200);
    await render(hbs`<Admin::Email::Dkim />`);

    assert.equal(DkimPage.emptyDkimConfigsMsg, this.intl.t('fs.module_admin.email.configs.dkim.no_verified_email'), "Empty dkim configs list message should match")
    assert.ok(errorFlash.calledOnce);
  });

  test('should render the breadcrumb properly', async function (assert) {
    this.store = this.owner.lookup('service:store');
	this.store.pushPayload(workspaceListData);
    stubCurrentAccount({ currentWorkspaceId: 1, isSingleWsMode: false });
    await render(hbs`<Admin::Email::Dkim />`);

    assert.ok(breadCrumb.globalWorkspace);
    assert.dom('.long-breadcrumbs').exists('Breadcrumb rendered properly');
    assert.dom('[data-test-id="global-workspace"]').exists('First level rendered properly');
    assert.dom('[data-test-id="email-configs"]').exists('Second level rendered properly');
    assert.dom('[data-test-id="dkim-authentication"]').exists('Third level rendered properly');
  });
});
