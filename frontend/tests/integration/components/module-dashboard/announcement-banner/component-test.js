import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import ANNOUNCEMENT_FIXTURES from 'freshservice/mirage/fixtures/announcements';
import AnnouncementPage from 'freshservice/tests/pages/components/module-dashboard/announcement'
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

function findAnnouncement(id) {
	return AnnouncementPage.announcementBanner.list.toArray().find(({ dataTestId }) =>
		dataTestId === `announcement-banner-${id}`);
}

async function renderComponent() {
	await render(hbs`
			<div id="announcement-wrapper">
				<ModuleDashboard::AnnouncementBanner />
			</div>
		`);
}

module('Integration | Component | module-dashboard | announcement-banner', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function () {
		stubCurrentUser(PLAY_GOD_USER);
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			router: this.owner.lookup('service:router'),
			sinon: getSinonContext(),
		});

		this.server.loadFixtures('announcements');
		this.server.loadFixtures('users');
		this.user = await this.store.findRecord('user', 1);
	});

	test('Should show announcement banner properly', async function (assert) {
		await renderComponent();

		assert.ok(AnnouncementPage.announcementBanner.isVisible, "Announcement banner was visible");
		assert.equal(AnnouncementPage.announcementBanner.title,
			this.intl.t('fs.dashboard.announcements.title'), "Announcement banner title should match");

		const ALL_VISIBLE_ANNOUNCEMENTS = ANNOUNCEMENT_FIXTURES.filter(({ is_read }) => !is_read);
		assert.equal(AnnouncementPage.announcementBanner.list.length,
			ALL_VISIBLE_ANNOUNCEMENTS.length, "Announcement banner item count should match");
		const EXPECTED_BANNER_LIST = {
			title: ALL_VISIBLE_ANNOUNCEMENTS[0].title,
			body: ALL_VISIBLE_ANNOUNCEMENTS[0].body,
			username: this.user.name,
		}
		const { title, body, username } = AnnouncementPage.announcementBanner.list[0];
		assert.deepEqual({ title, body, username }, EXPECTED_BANNER_LIST, "Banner list content was rendered properly");
	});

	test('Should toggle modal on announcements button click', async function (assert) {
		await renderComponent();

		await AnnouncementPage.clickAnnouncementsBtn();
		assert.ok(AnnouncementPage.announcementModal.isVisible, "Modal was visible");
	});

	test('Should mark as read an announcement on `mark as read` button click', async function (assert) {
		const mockRequest = this.sinon.fake(() => ({ message: 'success' }));
		this.server.post('api/_/announcements/:id/mark_as_read', mockRequest);
		await renderComponent();

		assert.ok(!!findAnnouncement(ANNOUNCEMENT_FIXTURES[0].id), "Announcement was visible");

		await AnnouncementPage.announcementBanner.list[0].clickMarkReadBtn();

		assert.notOk(!!findAnnouncement(ANNOUNCEMENT_FIXTURES[0].id), "Announcement was removed from the list");
		assert.ok(mockRequest.calledOnce, "Mark as read api was called once");
	});

	test('Should mark as read an announcement and remove from banner list', async function (assert) {
		await renderComponent();

		assert.ok(!!findAnnouncement(ANNOUNCEMENT_FIXTURES[0].id), "Announcement was visible");

		await AnnouncementPage.announcementBanner.list[0].clickDetailsBtn();
		assert.ok(AnnouncementPage.announcementModal.isVisible, "Modal was visible");
	});

	test('Should check the announcement banner navigation if announcement > 1', async function (assert) {
		await renderComponent();

		assert.ok(AnnouncementPage.announcementBanner.isNavigationVisible, "Navigation was visible for more than 1 announcement");
		await AnnouncementPage.announcementBanner.clickNext();
		assert.equal(findAnnouncement(2).title,
			ANNOUNCEMENT_FIXTURES[1].title, "Should navigate to next announcement");
		await AnnouncementPage.announcementBanner.clickNext();
		assert.equal(findAnnouncement(1).title,
			ANNOUNCEMENT_FIXTURES[0].title, "Should navigate to next announcement");
		await AnnouncementPage.announcementBanner.clickPrev();
		assert.equal(findAnnouncement(2).title,
			ANNOUNCEMENT_FIXTURES[1].title, "Should navigate to previous announcement");
	});
})
