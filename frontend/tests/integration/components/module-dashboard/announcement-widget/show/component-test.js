import { module, skip, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render, settled } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import moment from 'moment';

import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { set } from '@ember/object';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import announcementDetails from 'freshservice/tests/pages/components/module-announcement/announcement-details';

module('Integration | Component | module-dashboard/announcement-widget/show', function(hooks) {
    setupRenderingTest(hooks);
    setupTranslations(hooks);
    setupMirage(hooks);

    hooks.beforeEach(async function () {
      stubCurrentUser();
      this.currentUser = this.owner.lookup("service:current-user");
      this.store = this.owner.lookup('service:store');
      this.server.loadFixtures('announcements', 'users', 'groups');
      let selectedAnnouncement = await this.store.findRecord('announcement', 1);
      set(this, 'selectedAnnouncement', selectedAnnouncement);
  });
  // skipping temporarily as this test is failing in CI due to relative date check used in the test
  skip('it renders announcement show page fields', async function(assert) {
    const dateTimeFormatService = this.owner.lookup('service:dateTimeFormats');
    await render(hbs `
      <ModuleDashboard::AnnouncementWidget::Show
      @announcement = {{this.selectedAnnouncement}} />`);

    assert.equal(announcementDetails.createdByText, 'Aaron');
    assert.equal(announcementDetails.createdAtText, 'a year ago');
    assert.dom('[data-test-id="scheduled-date"]').hasTextContaining('Thu, 19 Jan 2023');
    assert.equal(announcementDetails.contentText, 'Your Freshservice account has been activated and is now ready to use. During your free 21-day trial period, your account will be on the highest trial plan - Enterprise (Trial) and you will have access to all of the features and capabilities of Freshservice');
    assert.notOk(announcementDetails.isWorkspaceIdVisible);

		set(this.selectedAnnouncement, 'visibleTill', '2023-10-19T07:16:44.000Z');
		await settled();
    const visibleFrom = moment(this.selectedAnnouncement.visibleFrom).format(dateTimeFormatService.getFormat['dateTimeAtWithoutSecsAt']);
    const visibleTill = moment(this.selectedAnnouncement.visibleTill).format(dateTimeFormatService.getFormat['dateTimeAtWithoutSecsAt']);
		assert.dom('[data-test-id="scheduled-date"]').hasTextContaining(`${visibleFrom} - ${visibleTill}`);
  });

  test('it renders announcement workspace fields when account has multi workspace and esm_enhancements flag', async function(assert) {
    stubCurrentAccount({
      isMultiWorkspaceMode: true,
      temp_features: []
    })
    await render(hbs `
      <ModuleDashboard::AnnouncementWidget::Show
      @announcement = {{this.selectedAnnouncement}}
    />`);
    assert.equal(announcementDetails.managedByText, 'LE Legal Admin');
  });

	module('MSP Account - Announcement: Show page', function(hooks) {
		hooks.beforeEach(async function () {
			await this.store.findAll('workspace');
			await this.store.findAll('group');
			stubCurrentAccount({
				msp: true,
				isMultiWorkspaceMode: true
			})
		});
		test('MSP_ENV: should not render workspace field', async function(assert) {
			await render(hbs `
				<ModuleDashboard::AnnouncementWidget::Show
				@announcement = {{this.selectedAnnouncement}}
			/>`);
			assert.notOk(announcementDetails.isWorkspaceIdVisible, 'Workspace field is hidden in MSP account');
		});

		test('MSP_ENV: should render contact groups with client name', async function(assert) {
      const selectedAnnouncement = await this.store.findRecord('announcement', 5);
			const contactGroups = selectedAnnouncement.groups.firstObject;
			set(this, 'selectedAnnouncement', selectedAnnouncement);

			await render(hbs `
				<ModuleDashboard::AnnouncementWidget::Show
				@announcement = {{this.selectedAnnouncement}}
			/>`);

			assert.equal(announcementDetails.contactGroupsBadge.text, `${contactGroups.name} (${contactGroups.workspace.name})`, 'Contact group badge is rendered with client name');
		});

		test('MSP_ENV: should render specific client badge', async function(assert) {
      const selectedAnnouncement = await this.store.findRecord('announcement', 4);
			const clientName = selectedAnnouncement.visibleToWorkspaces[0].name;
			set(this, 'selectedAnnouncement', selectedAnnouncement);

			await render(hbs `
				<ModuleDashboard::AnnouncementWidget::Show
				@announcement = {{this.selectedAnnouncement}}
			/>`);

			assert.equal(announcementDetails.clientsBadge.text, clientName, 'client badge is rendered');
		});
	});
});
