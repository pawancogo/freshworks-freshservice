import Service from '@ember/service';
import { A } from "@ember/array";
import { module, test, skip } from 'qunit';
import { setupRenderingTest } from "ember-qunit";
import { render } from "@ember/test-helpers";
import { hbs } from "ember-cli-htmlbars";
import { setupMirage } from "ember-cli-mirage/test-support";
import { setupTranslations } from "freshservice/tests/lib/intl";
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import VIEW_SUBSCRIBERS_LIST from 'freshservice/tests/pages/components/admin/status-page/subscribers/list';
import IMPORT_SUBSCRIBERS from 'freshservice/tests/pages/components/admin/status-page/subscribers/import';

const TEST_ACCOUNT = {
	isSingleWsMode: false,
	currentWorkspaceId: 1,
	features: ["status_page"]
};

class MOCK_STORE_SERVICE extends Service {
	query() {
		// Rejecting empty array for error scenario.
		//eslint-disable-next-line
		return Promise.reject(A([]));
	}
}

const MOCK_DATA =  {
	fileName: 'demo.csv',
	fileType: 'text/csv'
}

async function renderComponent() {
	await render(hbs`<Admin::StatusPage::Subscribers::List @model={{this.statusPageModel}} />`);
}

module("Integration | Component | admin | status-page | subscribers | list", function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(async function () {
		stubCurrentAccount(TEST_ACCOUNT);
		// eslint-disable-next-line ember/no-private-routing-service
		this.owner.lookup('router:main').setupRouter();
		this.store = this.owner.lookup('service:store');
		this.server.createList("status-page", 1);
		const model = await this.store.findAll('status-page');
		this.statusPageModel = model.firstObject;
	});

	hooks.after(function () {
		this.owner.destroy("service:current-account");
		this.owner.destroy('service:store');
	});

	test("it should display the manage subscribers page name and tabs", async function (assert) {

		// Load component
		await renderComponent();

		// Assert the default Subscribers list page with title and tabs initialization.
		assert.equal(VIEW_SUBSCRIBERS_LIST.pageTitle, this.intl.t('fs.status_page.side_bar.subscriber.title'), "Subscribers list page title rendered successfully");
		assert.ok(VIEW_SUBSCRIBERS_LIST.allSubscribersTabActive, "By default all subscribers tab is active");
	});

	test("it should display the all subscribers tab table view", async function (assert) {
		this.server.createList("subscriber", 33);

		// Load component
		await renderComponent();

		// Assert the subscriber list table (All subscribers).
		assert.ok(VIEW_SUBSCRIBERS_LIST.allSubscribersTableVisible, "Subscribers list page table rendered successfully");
		assert.equal(VIEW_SUBSCRIBERS_LIST.allSubscribersTableRowCount, 30, "Subscribers information per page 30 rows got rendered successfully");

		// click on next page button in the pagination under subscriber table.
		await VIEW_SUBSCRIBERS_LIST.clickNextPage();

		assert.equal(VIEW_SUBSCRIBERS_LIST.allSubscribersTableRowCount, 3, "Subscribers information per page 3 rows got rendered successfully");
	});

	test("it should display the active and unverified subscribers tab table views", async function (assert) {
		this.server.createList("subscriber", 32);

		// Load component
		await renderComponent();

		// Assert the subscriber list table (All subscribers).
		assert.ok(VIEW_SUBSCRIBERS_LIST.allSubscribersTableVisible, "Subscribers list page table rendered successfully");

		// click on active subscribers tab button under subscriber page.
		await VIEW_SUBSCRIBERS_LIST.clickActiveSubscribersTab();

		assert.equal(VIEW_SUBSCRIBERS_LIST.activeSubscribersTableRowCount, 16, "Active Subscribers information per page 2 rows got rendered successfully");

		// click on unverified subscribers tab button under subscriber page.
		await VIEW_SUBSCRIBERS_LIST.clickUnverifiedSubscribersTab();

		assert.equal(VIEW_SUBSCRIBERS_LIST.unverifiedSubscribersTableRowCount, 16, "Unverified Subscribers information per page 28 rows got rendered successfully");

		// click on all subscribers tab button under subscriber page.
		await VIEW_SUBSCRIBERS_LIST.clickAllSubscribersTab();

		assert.equal(VIEW_SUBSCRIBERS_LIST.allSubscribersTableRowCount, 30, "All Subscribers information per page 30 rows got rendered successfully");
	});

	test("it should display the sorted subscribers list table views", async function (assert) {
		this.server.createList("subscriber", 30);

		// Load component
		await renderComponent();

		// click on email column header to sort in ascending order.
		await VIEW_SUBSCRIBERS_LIST.clickSortEmailHeader();

		assert.equal(VIEW_SUBSCRIBERS_LIST.tableFirstRowColumnValue.objectAt(0).emailField, "ana.parker9@gmail.com", "Subscriber list sorted with descending order");

		// click on email column header to sort in descending order.
		await VIEW_SUBSCRIBERS_LIST.clickSortEmailHeader();

		assert.equal(VIEW_SUBSCRIBERS_LIST.tableFirstRowColumnValue.objectAt(0).emailField, "ana.parker1@gmail.com", "Subscriber list sorted with ascending order");
	});

	test("it should display empty state if subscriber list is not loaded", async function (assert) {
		this.owner.unregister('service:store');
		this.owner.register('service:store', MOCK_STORE_SERVICE);

		// Load component
		await renderComponent();

		assert.equal(VIEW_SUBSCRIBERS_LIST.emptyText, this.intl.t('fs.status_page.subscribers.empty_state.no_subscribers'));

	});

	test("it should show subscribers limit reached banner if the limit is reached", async function (assert) {
		this.server.isRawCountLimit = true;

		await renderComponent();

		assert.ok(VIEW_SUBSCRIBERS_LIST.isBannerPresent, 'Alert banner is shown up if the subscriber limit is reached')
	});

	test("it should open the import modal when the import button is clicked", async function (assert) {
		await renderComponent();

		assert.ok(VIEW_SUBSCRIBERS_LIST.isMoreActionsBtnPresent)
		await VIEW_SUBSCRIBERS_LIST.openSubMenu();
		await VIEW_SUBSCRIBERS_LIST.clickImportSubscriberButton();

		assert.ok(VIEW_SUBSCRIBERS_LIST.isImportModalOpened, 'Import modal is opened once the user clicks on import button');
	})

	skip("it should show subscriber import modal when clicked on subscriber import button", async function (assert) {
		let successToastrSpy = spyFlashMessage('success');

		await renderComponent();

		assert.ok(VIEW_SUBSCRIBERS_LIST.isMoreActionsBtnPresent)
		await VIEW_SUBSCRIBERS_LIST.openSubMenu();
		await VIEW_SUBSCRIBERS_LIST.clickImportSubscriberButton();

		const fileName = MOCK_DATA.fileName;
		const fileType = MOCK_DATA.fileType;

		await IMPORT_SUBSCRIBERS.addAttachment({ files: [new File([fileName], fileName, { type: fileType })] })
		assert.ok(IMPORT_SUBSCRIBERS.attachmentsCount, 1, 'Attachment Added');

		await IMPORT_SUBSCRIBERS.importSubscriberList();

		assert.ok(
			await successToastrSpy.calledWithExactly(
				this.intl.t('fs.status_page.subscribers.subscriber_import.import_in_progress')
			)
		);
		assert.notOk(IMPORT_SUBSCRIBERS.isImportModlePresent);
	});

	skip("it should close the subscriber import model", async function (assert) {

		await renderComponent();

		assert.ok(VIEW_SUBSCRIBERS_LIST.isMoreActionsBtnPresent)
		await VIEW_SUBSCRIBERS_LIST.openSubMenu();
		await VIEW_SUBSCRIBERS_LIST.clickImportSubscriberButton();

		await IMPORT_SUBSCRIBERS.cancelSubscriberImport();

		assert.notOk(IMPORT_SUBSCRIBERS.isImportModlePresent);
	});
})
