import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set } from '@ember/object';
import announcementDetails from 'freshservice/tests/pages/components/module-announcement/announcement-details';

const EDIT_ANNOUNCEMENT_PRIVILEGE = {
  userData: {
    privileged_workspaces: {
      edit_announcements: [12],
    },
    unaccessible_workspace_ids: []
  },
  privileges: ["edit_announcements"],
}

const DELETE_ANNOUNCEMENT_PRIVILEGE = {
  userData: {
    privileged_workspaces: {
      delete_announcements: [12],
    },
    unaccessible_workspace_ids: []
  },
  privileges: ["delete_announcements"]
}

const CREATE_ANNOUNCEMENT_PRIVILEGE = {
  userData: {
    privileged_workspaces: {
      create_announcements: [12],
    },
    unaccessible_workspace_ids: []
  },
  privileges: ["create_announcements"],
  userId: 1
}

module('Integration | Component | module-dashboard/announcement-widget/more-button', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);
  setupMirage(hooks);

  hooks.beforeEach(async function () {
      stubCurrentUser();
      this.currentUser = this.owner.lookup("service:current-user");
      this.store = this.owner.lookup('service:store');
      this.server.loadFixtures('announcements');
      let selectedAnnouncement = await this.store.findRecord('announcement', 1);
      set(this, 'selectedAnnouncement', selectedAnnouncement);
  });

  test('User can edit announcement if user has edit_announcements privilege', async function(assert) {
    stubCurrentUser(EDIT_ANNOUNCEMENT_PRIVILEGE);
    await render(hbs `<ModuleDashboard::AnnouncementWidget::MoreButton
      @dataTestId         = "announcemts-more-btn"
      @announcement       = {{this.selectedAnnouncement}} />`);

  await announcementDetails.clickMoreButton();
  assert.ok(announcementDetails.isEditButtonVisible);
  });

  test('User can edit their own announcement if the user has create_announcement and doesn`t have edit_announcements privilege with workspaceId', async function(assert) {
    set(this, 'selectedAnnouncement.createdById', 1);
    stubCurrentUser(CREATE_ANNOUNCEMENT_PRIVILEGE);

    await render(hbs `<ModuleDashboard::AnnouncementWidget::MoreButton
      @dataTestId         = "announcemts-more-btn"
      @announcement       = {{this.selectedAnnouncement}} />`);

    await announcementDetails.clickMoreButton();
    assert.ok(announcementDetails.isEditButtonVisible);
  });

  test('if edit action invoked successfully', async function(assert) {
    assert.expect(1);
    set(this, 'handleOnEditClick', () => { assert.ok('Edit action was called') })
    stubCurrentUser(EDIT_ANNOUNCEMENT_PRIVILEGE);

    await render(hbs `<ModuleDashboard::AnnouncementWidget::MoreButton
      @dataTestId         = "announcemts-more-btn"
      @announcement       = {{this.selectedAnnouncement}}
      @handleOnEditClick={{this.handleOnEditClick}} />`);

    await announcementDetails.clickMoreButton();
    await announcementDetails.clickEditButton();
  });

  test('if delete action invoked successfully', async function(assert) {
    assert.expect(1);
    set(this, 'handleOnDeleteClick', () => { assert.ok('Delete action was called') })
    stubCurrentUser(DELETE_ANNOUNCEMENT_PRIVILEGE);

    await render(hbs `<ModuleDashboard::AnnouncementWidget::MoreButton
      @dataTestId         = "announcemts-more-btn"
      @announcement       = {{this.selectedAnnouncement}}
      @handleOnDeleteClick={{this.handleOnDeleteClick}} />`);
    await announcementDetails.clickMoreButton();
    await announcementDetails.clickDeleteButton();
  })
});
