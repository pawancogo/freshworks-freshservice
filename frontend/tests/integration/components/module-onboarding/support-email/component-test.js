import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { triggerCopySuccess } from 'ember-cli-clipboard/test-support';
import { set, setProperties } from '@ember/object';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import supportEmailPage from 'freshservice/tests/pages/components/module-onboarding/support-email';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

module('Integration | Component | module-onboarding/support-email', function(hooks) {
  setupRenderingTest(hooks);
  setupMirage(hooks);
  setupTranslations(hooks);

  const renderComponent = async function() {
    await render(hbs`
      <ModuleOnboarding::SupportEmail
        @showSupportEmailModal={{this.showSupportEmailModal}}
        @toggleModal={{this.toggleModal}}
      />`);
  };

  hooks.beforeEach(async function() {
    stubCurrentAccount({
      msp: true,
      isMultiWorkspaceMode: true
    });

    this.store = this.owner.lookup('service:store');
    this.set('showSupportEmailModal', true);
    this.set('toggleModal', () => {
      this.set('showSupportEmailModal', false);
    });
		setProperties(this, {
			showSupportEmailModal: true,
			toggleModal: () => {
				set(this, 'showSupportEmailModal', !this.showSupportEmailModal);
			},
			mspClientId: 3, // MSP client ID
			mspClientName: 'MSP client'
		});


    // Create global email config using mirage
    this.server.create('email-config', {
      workspace_id: GLOBAL_WORKSPACE_DISPLAY_ID
    });
		this.store.pushPayload({ workspaces: [{
			"id": this.mspClientId,
			"name": this.mspClientName,
			"description": "Best for managing HR cases including employee onboarding and offboarding",
			"primary": true,
			"state": "active",
			"preferences": {
					"logo_id": 1
			},
			"template_type": "hr",
			"workspace_logo": "/assets/logos/misc/workspace_logo.ico",
			"agent_ids": [14, 15, 17],
			"restricted": false,
			"deletable_workspace": true,
			"publishable_workspace": true,
			"business_workspace": true
			}] });

    // Load workspaces into store
    await this.store.findAll('workspace');

		await renderComponent();
  });

  hooks.afterEach(function() {
    this.store.unloadAll('workspace');
  });

  test('MSP_ENV: renders the modal with global support email section', async function(assert) {
    assert.true(supportEmailPage.isVisible, 'Support email modal is rendered');
    assert.ok(supportEmailPage.globalSection.title, 'Global section title is rendered');
    assert.ok(supportEmailPage.globalSection.info, 'Global section info is rendered');
  });

  test('MSP_ENV: close button closes the modal', async function(assert) {
    await supportEmailPage.closeButton();
    assert.false(this.showSupportEmailModal, 'Modal is closed when close button is clicked');
  });

  test('MSP_ENV: copies the support mail', async function(assert) {
		assert.equal(supportEmailPage.globalSection.copyButton.label, t('fs.common.copy'), 'Copy button has correct label');
		await triggerCopySuccess('.onboarding-global-support-email .btn-link-copy');
		assert.equal(supportEmailPage.globalSection.copyButton.label, t('fs.common.copied'), 'Copy button label changes to "Copied" after click');
  });

  test('MSP_ENV: client section is rendered correctly', async function(assert) {
		assert.ok(supportEmailPage.clientSection.title, 'Client section title is rendered');
    assert.ok(supportEmailPage.clientSection.info, 'Client section info is rendered');
    assert.true(supportEmailPage.hasIllustration, 'Support email illustration is rendered');
  });

  test('MSP_ENV: client field renders with MSP client by default', async function(assert) {
		assert.ok(supportEmailPage.clientSection.clientField.isVisible, 'Client field is rendered');
		assert.ok(supportEmailPage.clientSection.clientField.text.includes(this.mspClientName), 'Client field renders with MSP client name');
  });

	test('MSP_ENV: client field updates when a different client is selected', async function(assert) {
		const clientField = supportEmailPage.clientSection.clientField.dropdown;
		await clientField.trigger.click();
		await clientField.input.fillIn('Test');
		assert.ok(clientField.options.list.length, 'Dropdown options are rendered');
		await clientField.options.list[0].click();
		assert.ok(clientField.text, 'Client field updates with selected client');
	});


  test('MSP_ENV: mailbox links have correct hrefs', async function(assert) {
		assert.equal(supportEmailPage.globalSection.addMailboxLink.href, '/ws/1/admin/email_configs', 'Add mailbox link has correct href');
    assert.equal(supportEmailPage.globalSection.addMailboxLink.text, t('fs.common.add_mailbox'), 'Add mailbox link has correct text');
  });
});
