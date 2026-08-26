import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { t } from 'ember-intl/test-support';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import AudiencePageObject from 'freshservice/tests/pages/components/module-announcement/audience';
import { setupTranslations } from 'freshservice/tests/lib/intl';

import { MSP_AUDIENCE_FORM_SCHEMA } from 'freshservice/msp/constants/dashboard/announcement-widget';

module('Integration | Component | module-dashboard/announcement-widget/form/audience', function(hooks) {
  setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);

  const renderComponent = async () => {
    await render(hbs`
      <div id="announcement-actions"></div>
      <ModuleDashboard::AnnouncementWidget::Form::Audience @model={{this.model}} @isVisible={{true}} @goToNextTab={{this.goToNextTab}} @updateSingleTabError={{this.updateSingleTabError}} />
    `);
  }

  hooks.beforeEach(async function () {
		stubCurrentAccount({ temp_features: ["servicebot_announcements"] });

    this.store= this.owner.lookup('service:store');
    this.set('model', this.store.createRecord('announcement'));
      this.set('goToNextTab', () => {});
      this.set('updateSingleTabError', () => {});
      await renderComponent();
	});

  hooks.afterEach(function() {
    this.model.destroy();
  });

  test('it renders', async function(assert) {
    assert.true(AudiencePageObject.formWrapper.hasClass);

    assert.true(AudiencePageObject.formTitle.hasClass);
    assert.equal(AudiencePageObject.formTitle.text, `${this.intl.t('fs.dashboard.announcements.choose_audience')} *`);

    assert.true(AudiencePageObject.formInfo.hasClass);
    assert.equal(AudiencePageObject.formInfo.text, this.intl.t('fs.dashboard.announcements.choose_audience_info'));

    assert.true(AudiencePageObject.formNote.hasClass);
    assert.equal(AudiencePageObject.formNote.text, this.intl.t('fs.dashboard.announcements.choose_audience_note'));

    assert.true(AudiencePageObject.agentsRadioGroup.isPresent);
    assert.true(AudiencePageObject.requestersRadioGroup.isPresent);
    assert.true(AudiencePageObject.departmentsField.isVisible);
  });

  test('should hide agent and requester group fields', async function(assert) {
    assert.false(AudiencePageObject.agentGroupsField.isVisible);
    assert.false(AudiencePageObject.requesterGroupsField.isVisible);
  });

  test('should set agents and requesters radio to none when announcement is new', async function(assert) {
    assert.true(AudiencePageObject.agentsNoneRadio.isChecked);
    assert.true(AudiencePageObject.requestersNoneRadio.isChecked);
  });

  test('should show agent group field when agentGroupsRadio is checked', async function(assert) {
    await AudiencePageObject.agentGroupsRadio.click();

    assert.true(AudiencePageObject.agentGroupsField.isVisible);
  });

  test('should show requester group field when requesterGroupsRadio is checked', async function(assert) {
    await AudiencePageObject.requesterGroupsRadio.click();

    assert.true(AudiencePageObject.requesterGroupsField.isVisible);
  });

  test('should hide departments field when agents and requesters radio buttons are set to all', async function(assert) {
    await AudiencePageObject.agentsAllRadio.click();
    await AudiencePageObject.requestersAllRadio.click();
    assert.false(AudiencePageObject.departmentsField.isVisible);
  });

  test('proceeding with NONE audience sets visibleInPortal to false', async function(assert) {
    assert.true(AudiencePageObject.agentsNoneRadio.isChecked);
    assert.true(AudiencePageObject.requestersNoneRadio.isChecked);
    await AudiencePageObject.proceedToChannelTab();
    assert.equal(this.model.visibility, 'none', 'visibility should be NONE when proceeding with NONE audience');
    assert.false(this.model.visibleInPortal, 'visibleInPortal should be false after proceeding');
  });

	module('MSP Account - Announcement: Audience form', function(hooks) {
		hooks.beforeEach(async function() {
      stubCurrentAccount({
        msp: true,
				isMultiWorkspaceMode: true,
      });
			await this.store.findAll('workspace');
			this.server.loadFixtures('announcements');
			this.server.loadFixtures('groups');
			await this.store.findAll('group');
    });

		hooks.afterEach(function() {
			this.store.unloadAll('workspace');
		});

		test('MSP_ENV: should render all the contact options', async function(assert) {
			const CONTACT_OPTIONS = MSP_AUDIENCE_FORM_SCHEMA.fields[2].fieldOptions.options;
			assert.expect(7 + CONTACT_OPTIONS.length);
			await renderComponent();

			// contacts
			assert.equal(AudiencePageObject.contacts.label.text, t('fs.modules.Contacts'), 'Contacts field is rendered');
			const contactOptions = AudiencePageObject.contacts.options;
			assert.equal(contactOptions.length, 4, 'All contact options are rendered');
			contactOptions.forEach((option, index) => {
				assert.equal(option.label.text, t(CONTACT_OPTIONS[index].label), 'Contact option is rendered');
			});
			assert.ok(contactOptions[0].input.isChecked, 'Contacts-None is checked by default');
			assert.ok(AudiencePageObject.specificClientsField.isHidden, 'Specific clients autocomplete field is hidden');
			assert.ok(AudiencePageObject.requesterGroupsField.isHidden, 'Contact groups field is hidden');
			await AudiencePageObject.agentsAllRadio.click();

			// select specific clients
			await contactOptions[2].input.click();
			assert.equal(AudiencePageObject.specificClientsField.label.text, `${t('fs.common.select_clients')} *` ,'Specific clients autocomplete field is visible');

			await contactOptions[3].input.click();
			assert.ok(AudiencePageObject.requesterGroupsField.isVisible, 'Contact groups field is visible');
		});

		test('MSP_ENV: should render edit announcement with selected specific client', async function(assert) {
			const announcement = await this.store.findRecord('announcement', 4);
			this.set('model', announcement);
			const selectedClient = this.store.peekRecord('workspace', announcement.visibleToWorkspaceIds[0]);
			await renderComponent();
			assert.equal(AudiencePageObject.specificClientsField.dropdown.selectedOption.text, selectedClient.name, 'Specific clients field is prefilled with selected client');
		});

		test('MSP_ENV: should render edit announcement with selected contact group', async function(assert) {
			const announcement = await this.store.findRecord('announcement', 5);
			await announcement.groups;
			this.set('model', announcement);
			await renderComponent();
			const selectedContactGroup = announcement.groupData[0];
			assert.equal(AudiencePageObject.requesterGroupsField.dropdown.selectedOption.text, `${selectedContactGroup.value} (${selectedContactGroup.workspace.name})`, 'Contact group field is prefilled with selected contact group');
		});

		test('MSP_ENV: should hide departments field', async function(assert) {
			await renderComponent();
			assert.ok(AudiencePageObject.departmentsField.isHidden, 'Departments field is hidden');
		});

		test('MSP_ENV: proceeding with NONE audience sets visibleInPortal to false', async function(assert) {
			await renderComponent();
			assert.true(AudiencePageObject.agentsNoneRadio.isChecked);
			assert.true(AudiencePageObject.requestersNoneRadio.isChecked);
			await AudiencePageObject.proceedToChannelTab();
			assert.equal(this.model.visibility, 'none', 'visibility should be NONE when proceeding with NONE audience');
			assert.false(this.model.visibleInPortal, 'visibleInPortal should be false after proceeding');
		});
	});
});
