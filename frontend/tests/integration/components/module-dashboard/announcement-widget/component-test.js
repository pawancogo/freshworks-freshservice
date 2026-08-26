import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { getSinonContext, setupSinonSandbox } from "freshservice/tests/lib/sinon-context";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import ANNOUNCEMENT_FIXTURES from 'freshservice/mirage/fixtures/announcements';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import AnnouncementWidgetPage from 'freshservice/tests/pages/components/module-dashboard/announcement'
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

const TEST_USER = {
	privileges: ['create_announcements', 'delete_announcements', 'edit_announcements'],
}

module('Integration | Component | module-dashboard | announcement-widget', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);

	hooks.beforeEach(async function () {
		this.sinon = getSinonContext();
		stubCurrentUser(TEST_USER)

		this.server.loadFixtures('announcements');
		this.server.loadFixtures('users');
	});

	test('MSP_ENV: shows New button when msp_client_acl enabled and user has workspace ability', async function (assert) {
		stubCurrentAccount({
			msp: true,
			temp_features: ['msp_client_acl']
		});

		// spy on hasAbilities to ensure workspaceId is passed
		const currentUser = this.owner.lookup('service:current-user');
		this.sinon.stub(currentUser, 'hasAbilities').returns(true);

		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);

		assert.ok(AnnouncementWidgetPage.announcementModal.isNewBtnVisible, 'New announcement button should be visible');
		// ensure hasAbilities is called with workspace display id when msp_client_acl is on
		let calledWithWorkspace = currentUser.hasAbilities.getCalls().some(({ args }) => {
			return Array.isArray(args[0]) && args[0].includes('create_announcements') && args[1] === GLOBAL_WORKSPACE_DISPLAY_ID;
		});
		assert.ok(calledWithWorkspace, 'hasAbilities was called with GLOBAL_WORKSPACE_DISPLAY_ID');
	});

	test('MSP_ENV: hides New button when msp_client_acl enabled and user lacks workspace ability', async function (assert) {
		stubCurrentAccount({
			msp: true,
			temp_features: ['msp_client_acl']
		});

		const currentUser = this.owner.lookup('service:current-user');
		this.sinon.stub(currentUser, 'hasAbilities').returns(false);

		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);

		assert.notOk(AnnouncementWidgetPage.announcementModal.isNewBtnVisible, 'New announcement button should be hidden');
	});

	test('MSP_ENV: shows New button based on global ability (no workspace id) when msp_client_acl is disabled', async function (assert) {
		stubCurrentAccount({
			msp: true
		});

		const currentUser = this.owner.lookup('service:current-user');
		this.sinon.stub(currentUser, 'hasAbilities').returns(true);
		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);

		assert.ok(AnnouncementWidgetPage.announcementModal.isNewBtnVisible, 'New announcement button should be visible');
		let calledWithoutWorkspace = currentUser.hasAbilities.getCalls().some(({ args }) => {
			return Array.isArray(args[0]) && args[0].includes('create_announcements') && typeof args[1] === 'undefined';
		});
		assert.ok(calledWithoutWorkspace, 'hasAbilities was called without workspace id');
	});

	test('shows New button based on global ability (no workspace id) when msp_client_acl is enabled', async function (assert) {
		stubCurrentAccount({
			temp_features: ['msp_client_acl']
		});

		const currentUser = this.owner.lookup('service:current-user');
		this.sinon.stub(currentUser, 'hasAbilities').returns(true);
		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);

		assert.ok(AnnouncementWidgetPage.announcementModal.isNewBtnVisible, 'New announcement button should be visible');
		let calledWithoutWorkspace = currentUser.hasAbilities.getCalls().some(({ args }) => {
			return Array.isArray(args[0]) && args[0].includes('create_announcements') && typeof args[1] === 'undefined';
		});
		assert.ok(calledWithoutWorkspace, 'hasAbilities was called without workspace id');
	});

	test('Should render announcements widget with initial elements', async function (assert) {
		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);

		const EXPECTED_ANNOUNCEMENTS = ANNOUNCEMENT_FIXTURES.filter(({ state }) => state === 'active');
		assert.equal(AnnouncementWidgetPage.announcementModal.title,
			this.intl.t('fs.dashboard.announcements.title'), "Announcement title should match");
		assert.ok(AnnouncementWidgetPage.announcementModal.isNewBtnVisible, "New announcement button was visible");
		assert.ok(AnnouncementWidgetPage.announcementModal.isFilterDropdownVisible, "Filter announcement dropdown was visible");
		await AnnouncementWidgetPage.announcementModal.openFilterDropdown();
		assert.equal(AnnouncementWidgetPage.announcementModal.filters.length, 4, "Filters count should match");
		assert.equal(AnnouncementWidgetPage.announcementModal.list.length,
			EXPECTED_ANNOUNCEMENTS.length, "Rendered announcement count should match");
	});

	test('should fetch new announcements on filter change', async function (assert) {
		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);

		const EXPECTED_ANNOUNCEMENTS = ANNOUNCEMENT_FIXTURES.filter(({ state }) => state === 'archived');
		await FormFields.selectBasicDropdown('filter-announcemts', this.intl.t('fs.dashboard.announcements.filter.archived'));
		assert.equal(AnnouncementWidgetPage.announcementModal.list.length,
			EXPECTED_ANNOUNCEMENTS.length, "Rendered announcement count should match");
		assert.equal(AnnouncementWidgetPage.announcementModal.list[0].title, EXPECTED_ANNOUNCEMENTS[0].title, "First Card title should match");
	});

	test('should check announcements navigation properly on details page', async function (assert) {
		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);
		await AnnouncementWidgetPage.announcementModal.list[0].showDetails();

		const ACTIVE_ANNOUNCEMENTS = ANNOUNCEMENT_FIXTURES.filter(({ state }) => state === 'active');
		await AnnouncementWidgetPage.announcementModal.details.clickNext();
		assert.equal(AnnouncementWidgetPage.announcementModal.details.title,
			ACTIVE_ANNOUNCEMENTS[1].title, "Announcement title should match on next click");
		await AnnouncementWidgetPage.announcementModal.details.clickPrev();
		assert.equal(AnnouncementWidgetPage.announcementModal.details.title,
			ACTIVE_ANNOUNCEMENTS[0].title, "Announcement title should match on prev click");
	});

	test('should delete an announcement on details page and navigate to list page', async function (assert) {
		const mockRequest = this.sinon.fake();
		this.server.delete('/api/_/announcements/:id', mockRequest, 204);

		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);
		await AnnouncementWidgetPage.announcementModal.list[0].showDetails();

		await FormFields.selectBasicDropdown('announcements-more-btn', this.intl.t('fs.common.delete'));
		await AnnouncementWidgetPage.announcementModal.details.cancelDelete();
		await FormFields.selectBasicDropdown('announcements-more-btn', this.intl.t('fs.common.delete'));
		await AnnouncementWidgetPage.announcementModal.details.confirmDelete();
		assert.ok(mockRequest.calledOnce, "Delete api was called once");
		assert.ok(AnnouncementWidgetPage.announcementModal.isListVisible, "Announcement list was visible");
	});

	test('Should ask for confirmation if the "Back to Announcements" button is clicked with unsaved changes on the edit page.', async function (assert) {
		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);
		await AnnouncementWidgetPage.announcementModal.list[0].showDetails();

		await FormFields.selectBasicDropdown('announcements-more-btn', this.intl.t('fs.common.edit'));
		assert.ok(AnnouncementWidgetPage.announcementModal.isAnnouncementFormVisible, "Announcement form was visible on edit click");
		await AnnouncementWidgetPage.announcementModal.fillFormTitle('Test title');
		await AnnouncementWidgetPage.announcementModal.clickAnnouncementBackBtn();
		assert.ok(AnnouncementWidgetPage.announcementModal.unsavedPopup.isVisible, "Unsaved confirmation popup was visible");
		await AnnouncementWidgetPage.announcementModal.unsavedPopup.cancel();
		await AnnouncementWidgetPage.announcementModal.clickAnnouncementBackBtn();
		await AnnouncementWidgetPage.announcementModal.unsavedPopup.confirm();
		assert.ok(AnnouncementWidgetPage.announcementModal.isListVisible, "Announcement list was visible");
	});

	test('Should ask for confirmation if close modal icon is clicked with unsaved changes on the edit page.', async function (assert) {
		this.onModelClose = this.sinon.spy();
		await render(hbs`<ModuleDashboard::AnnouncementWidget @onModelClose={{this.onModelClose}} />`);

		await AnnouncementWidgetPage.announcementModal.list[0].showDetails();
		await FormFields.selectBasicDropdown('announcements-more-btn', this.intl.t('fs.common.edit'));
		await AnnouncementWidgetPage.announcementModal.fillFormTitle('Test title');
		await AnnouncementWidgetPage.announcementModal.closeModal();
		await AnnouncementWidgetPage.announcementModal.unsavedPopup.confirm();
		assert.ok(AnnouncementWidgetPage.announcementModal.isListVisible, "Announcement list was visible on discard changes if modal was dirty");
	});

	test('should check clicks from empty announcements state elements', async function (assert) {
		this.server.db.announcements.remove();
		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);

		await AnnouncementWidgetPage.announcementModal.emptyState.clickAllBtn();
		assert.ok(FormFields.getBasicDropdownSelectedText('filter-announcemts'),
			this.intl.t('fs.dashboard.announcements.filter.all'), "All filter was applied on `All announcements` button click");

		await AnnouncementWidgetPage.announcementModal.emptyState.clickNewBtn();
		assert.ok(AnnouncementWidgetPage.announcementModal.isAnnouncementFormVisible, "Announcement form was visible on `New Announcement` button click");
	});

	test('should open form page if provided externalSourceId was new', async function (assert) {
		await render(hbs`<ModuleDashboard::AnnouncementWidget @externalSourceId="new" />`);

		assert.ok(AnnouncementWidgetPage.announcementModal.isAnnouncementFormVisible, "Announcement form was visible");
	});

	test('should open details page if provided externalSourceId was an announcementId', async function (assert) {
		this.externalSourceId = 3;
		await render(hbs`<ModuleDashboard::AnnouncementWidget @externalSourceId={{this.externalSourceId}} />`);

		const EXPECTED_ANNOUNCEMENT_DETAIL = ANNOUNCEMENT_FIXTURES.find(({ id }) => id === this.externalSourceId);
		assert.equal(AnnouncementWidgetPage.announcementModal.details.title,
			EXPECTED_ANNOUNCEMENT_DETAIL.title, "Proper announcement title was visible on details page");

		await AnnouncementWidgetPage.announcementModal.clickAnnouncementBackBtn();
		assert.ok(AnnouncementWidgetPage.announcementModal.isListVisible, "Announcement list was visible on back button click");
	});

	test('should show api error message on details page if provided externalSourceId was an announcementId', async function (assert) {
		this.server.get("/api/_/announcements/:id", { errors: [{ status: '404' }] }, 500);
		await render(hbs`<ModuleDashboard::AnnouncementWidget @externalSourceId="1" />`);
		assert.equal(AnnouncementWidgetPage.announcementModal.details.notFoundMessage, this.intl.t('fs.dashboard.announcements.not_available'));
	});

	test('MSP_ENV: should render announcement widget in msp account', async function (assert) {
		stubCurrentAccount({
			msp: true,
		});
		await render(hbs`<ModuleDashboard::AnnouncementWidget />`);
		const EXPECTED_ANNOUNCEMENTS = ANNOUNCEMENT_FIXTURES.filter(({ state }) => state === 'active');
		assert.equal(AnnouncementWidgetPage.announcementModal.title,
			this.intl.t('fs.dashboard.announcements.title'), "Announcement title should match");
		assert.ok(AnnouncementWidgetPage.announcementModal.isNewBtnVisible, "New announcement button was visible");
		assert.ok(AnnouncementWidgetPage.announcementModal.isFilterDropdownVisible, "Filter announcement dropdown was visible");
		await AnnouncementWidgetPage.announcementModal.openFilterDropdown();
		assert.equal(AnnouncementWidgetPage.announcementModal.filters.length, 4, "Filters count should match");
		assert.equal(AnnouncementWidgetPage.announcementModal.list.length,
			EXPECTED_ANNOUNCEMENTS.length, "Rendered announcement count should match");
	});
});
