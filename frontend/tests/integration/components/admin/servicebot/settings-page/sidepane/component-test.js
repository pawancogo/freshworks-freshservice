import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, waitFor } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { A } from '@ember/array';
import SettingsSidepanePage from 'freshservice/tests/pages/components/admin/servicebot/settings/sidepane';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import settingsPageData from 'freshservice/mirage/fixtures/service_bot/settings-page';
import { setupMirage } from 'ember-cli-mirage/test-support';

const APP_CONSTANTS = {
  sidePane: {
    customizeBot: {
      title: 'fs.slack.info.customize_title',
      description: 'fs.slack.info.customize_app_desc',
      howToCustomize: 'fs.slack.info.how_to_customize',
      buttonText: 'fs.slack.info.customize_button',
      customizeBotText: 'fs.slack.info.customize_bot',
			descriptionForMultiWs: 'fs.slack.info.multi_ws_desc'
    },
    announcement: {
      title: 'fs.slack.announcement.announce_title',
      description: 'fs.slack.announcement.announce_desc',
      buttonText: 'fs.slack.announcement.announce_btn',
    },
    exploreApps: {
      title: 'fs.slack.knowledgeRepositories.title',
      description: 'fs.slack.knowledgeRepositories.desc',
      buttonText: 'fs.slack.knowledgeRepositories.btn',
      url: '/a/admin/marketplace/gallery?route=home'
    }
  }
}

const STUB_CREATE_USER = {
  privileges: ["create_announcements"]
}

const MULTIWSRESPONSE = {
  workspaces: [
    {
      customize_url: '/dummy-customize-url', // dummy customize URL for testing.
    },
  ]
};


module('Integration | Component | admin/servicebot/settings-page/sidepane', function(hooks) {
  setupRenderingTest(hooks);
  setupSinonSandbox(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);

  hooks.beforeEach(async function() {
    stubCurrentUser();
    stubCurrentAccount({
			subscription: {
				subscription_plan: 'Enterprise'
			},
			isSingleWsMode: false,
			currentWorkspaceId: 1,
		});
    this.appConstants = APP_CONSTANTS
    this.model = A(settingsPageData).findBy('name', 'slack');
	});

  test('it should show sidepane container', async function(assert) {
    await render(hbs`<Admin::Servicebot::SettingsPage::Sidepane
    @model = {{this.model}}
    @appConstants = {{this.appConstants}}/>`);

    assert.ok(SettingsSidepanePage.customizeContainer.isVisible, 'customize container is visible');
    assert.equal(SettingsSidepanePage.customizeContainer.title, this.intl.t('fs.slack.info.customize_title'), 'customize container title is correct for slack');
    assert.equal(SettingsSidepanePage.customizeContainer.description, this.intl.t('fs.slack.info.customize_app_desc'), 'customize container description is correct for slack');
    assert.equal(SettingsSidepanePage.customizeContainer.howToCustomize, this.intl.t('fs.slack.info.how_to_customize'), 'customize container how to customize text is correct for slack');
    assert.equal(SettingsSidepanePage.customizeContainer.buttonText, this.intl.t('fs.slack.info.customize_button'), 'customize container button text is correct for slack');
    assert
      .dom('[data-test-id="customizebot-container"] [data-test-id="servicebot-how-to-customize-link"] .ember-svg')
      .doesNotExist('how-to-customize link has no open-new-tab icon for slack');
  });

  test('it should show announcement container', async function(assert) {
    stubCurrentUser(STUB_CREATE_USER);
    await render(hbs`<Admin::Servicebot::SettingsPage::Sidepane
    @appConstants = {{this.appConstants}}/>`);

    assert.ok(SettingsSidepanePage.announcementContainer.isVisible, 'announcement container is visible');
    assert.equal(SettingsSidepanePage.announcementContainer.title, this.intl.t('fs.slack.announcement.announce_title'), 'announcement container title is correct');
    assert.equal(SettingsSidepanePage.announcementContainer.description, this.intl.t('fs.slack.announcement.announce_desc'), 'announcement container description is correct');
    assert.equal(SettingsSidepanePage.announcementContainer.buttonText, this.intl.t('fs.slack.announcement.announce_btn'), 'announcement container button text is correct');
  });


  test('it should open announcement modal when click on open Announcement button', async function(assert) {
    stubCurrentUser(STUB_CREATE_USER);
    await render(hbs`<Admin::Servicebot::SettingsPage::Sidepane
    @appConstants = {{this.appConstants}}/>`);

    assert.ok(SettingsSidepanePage.announcementContainer.isVisible, 'should display announcement container');
		await SettingsSidepanePage.announcementContainer.clickAnnouncementBtn();

    // Add a waitFor to ensure the modal has time to appear
    await waitFor('[data-test-id="announcement-form"]');
    assert.ok(SettingsSidepanePage.isAnnouncementModalVisible, 'should display announcement container');
  });

  test('It should not render hide customize now button if at least one workspace is present and multi-workspace feature is enable', async function(assert) {
    this.model = MULTIWSRESPONSE;
    await render(hbs`<Admin::Servicebot::SettingsPage::Sidepane
    @model = {{this.model}}
    @appConstants = {{this.appConstants}}/>`);
    const isWorkspacePresent = this.model.workspaces && this.model.workspaces.length > 0;
    assert.ok(isWorkspacePresent, 'Model has at least one workspace');
    assert.ok(SettingsSidepanePage.customizeContainer.customizeNowBtn.isHidden, 'Customize now button is hidden');
    assert.equal(SettingsSidepanePage.customizeContainer.description, this.intl.t('fs.slack.info.multi_ws_desc'), 'Customize now description is correct for multi-workspace');
  });

  test('it should not render customize-now button when customizeBot has no buttonText (gchat)', async function(assert) {
    this.model = { customize_url: 'https://chat.google.com/room/test' };
    this.appConstants = {
      appType: 'gchat',
      appSupportLink: 'https://support.example.com/gchat',
      sidePane: {
        customizeBot: {
          title: 'fs.gchat.info.customize_title',
          description: 'fs.gchat.info.customize_app_desc',
          howToCustomize: 'fs.gchat.info.how_to_customize'
        }
      }
    };
    await render(hbs`<Admin::Servicebot::SettingsPage::Sidepane
      @model={{this.model}}
      @appConstants={{this.appConstants}}
    />`);

    assert.ok(SettingsSidepanePage.customizeContainer.isVisible, 'customize container is visible');
    assert
      .dom('[data-test-id="customizebot-container"] [data-test-id="servicebot-how-to-customize-link"] .ember-svg')
      .exists('open-in-new-tab icon on how-to-customize link for gchat');
    assert
      .dom('[data-test-id="customizebot-container"] .btn.info-button')
      .doesNotExist('customize-now button omitted when buttonText is absent');
  });

  test('It should render customize now button in msteams app and should show the old description', async function(assert) {
    this.model = A(settingsPageData).findBy('name', 'msteams');
    this.appConstants = {
      sidePane: {
        customizeBot: {
          title: 'fs.msteams.info.customize_title',
          description: 'fs.msteams.info.customize_app_desc',
          buttonText: 'fs.msteams.info.customize_button',
          customizeBotText: 'fs.msteams.info.customize_bot',
          howToCustomize: 'fs.msteams.info.how_to_customize',
        },
      }
    }
    await render(hbs`<Admin::Servicebot::SettingsPage::Sidepane
    @model = {{this.model}}
    @appConstants = {{this.appConstants}}/>`);
    assert.equal(SettingsSidepanePage.customizeContainer.title, this.intl.t('fs.msteams.info.customize_title'), 'Customize container title is correct for msteams');
    assert.equal(SettingsSidepanePage.customizeContainer.description, this.intl.t('fs.msteams.info.customize_app_desc'), 'Customize container description is correct for msteams');
    assert.equal(SettingsSidepanePage.customizeContainer.buttonText, this.intl.t('fs.msteams.info.customize_button'), 'Customize container button text is correct for msteams');
  });

  test('it should show exploreApps container when virtualAgentEnabled flag is true', async function(assert) {
    stubCurrentAccount({
      subscription: {
        subscription_plan: 'Enterprise'
      },
      virtualAgentEnabled: true
    });

    await render(hbs`<Admin::Servicebot::SettingsPage::Sidepane
    @appConstants = {{this.appConstants}}/>`);

    assert.ok(SettingsSidepanePage.exploreAppsContainer.isVisible, 'exploreAppsContainer container is visible');
    assert.equal(SettingsSidepanePage.exploreAppsContainer.title, this.intl.t('fs.slack.knowledgeRepositories.title'));
    assert.equal(SettingsSidepanePage.exploreAppsContainer.description, this.intl.t('fs.slack.knowledgeRepositories.desc'));
    assert.equal(SettingsSidepanePage.exploreAppsContainer.buttonText, this.intl.t('fs.slack.knowledgeRepositories.btn'));
    assert.equal(SettingsSidepanePage.exploreAppsContainer.exploreAppsLink, '/a/admin/marketplace/gallery?route=home', 'should use the correct exploreApps URL');
  });

  test('it should not show exploreApps container when virtualAgentEnabled flag is false', async function(assert) {
    stubCurrentAccount({
      subscription: {
        subscription_plan: 'Pro'
      },
      virtualAgentEnabled: false
    });

    await render(hbs`<Admin::Servicebot::SettingsPage::Sidepane
    @appConstants = {{this.appConstants}}/>`);

    assert.notOk(SettingsSidepanePage.exploreAppsContainer.isVisible, 'exploreAppsContainer should not be visible when virtualAgentEnabled is false');
  });
});
