import { module, test } from 'qunit';
import { set } from '@ember/object';
import { waitFor, waitUntil, find } from '@ember/test-helpers';

import { setupApplicationTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from "freshservice/tests/lib/stub-current-account";
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { restoreAnnouncer, stubAnnouncer } from 'freshservice/tests/lib/stub-announcer';

import CatalogList from 'freshservice/tests/pages/components/module-service-request/list';
import PLAY_GOD_USER from 'freshservice/tests/constants/play-god-user';

const MOCK_ITEM_NAMES = [
	'Adobe Illustrator CC',
	'Adobe Photoshop CS6',
	'Adobe Premiere Pro CC',
	'All Adobe Products',
	'Adobe Indesign'
];

// To be removed after ERM flag clean up
const TEST_ACCOUNT = {
	temp_features: [],
};

async function performSearch(term) {
	CatalogList.search.fillSearch(term);
	await CatalogList.search.keyUp();	// To initiate the event for debounce
	return;
}

module('Acceptance | module-service-request/catalog-list', function(hooks) {
	setupApplicationTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function() {
		stubCurrentAccount(TEST_ACCOUNT);
		stubCurrentUser(PLAY_GOD_USER);
		set(this, 'announcerStub', stubAnnouncer());
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		set(this, 'store', this.owner.lookup('service:store'));
	});

	hooks.afterEach(function() {
		restoreAnnouncer(this.announcerStub);
		this.owner.destroy('service:store');
	});

	test('Should show All Items in the category list', async function(assert) {

		await CatalogList.visitDefault();

		let categoriesCount = this.store.peekAll('service-category').length;

		assert.equal(CatalogList.category.activeText, this.intl.t('fs.request_items.catalog_list.all_items'), 'Default active state should be All Items');
		assert.equal(CatalogList.category.count, categoriesCount + 1, 'Count should match the categories + 1 All Items');

	});


	test('Should load category items on clicking in category link', async function(assert) {

		await CatalogList.visitDefault();

		CatalogList.category.linkClickable();
		await waitFor('.list-catalog-items[data-test-id="list-dynamic-loader"]');

		// Showing Loaders
		assert.ok(CatalogList.item.isLoaderVisible, 'Loader visible');
		assert.notEqual(CatalogList.item.hasLabelInLoader, '', 'Loader has Label');

		await waitFor('#category-title');

		// 7 Items provided for HR Category in fixtures
		assert.equal(CatalogList.item.count, 7, 'Items inside category loaded');

	});


	test('Should load category by defualt when loaded via URL Param', async function(assert) {

		// 14th Category
		await CatalogList.visitITServiceCategory();
		// let categoryScrollTop = 0;

		assert.ok(CatalogList.category.isITServiceActive, 'Selected Category is active');

		// 3 Items provided for IT Service in fixtures
		assert.equal(CatalogList.item.count, 3, 'Items inside category loaded');

		assert.equal(CatalogList.item.list.objectAt(0).name, MOCK_ITEM_NAMES[0]);
		assert.equal(CatalogList.item.list.objectAt(1).name, MOCK_ITEM_NAMES[1]);
		assert.equal(CatalogList.item.list.objectAt(2).name, MOCK_ITEM_NAMES[2]);


		//Need to revisit since scroll in test suite is not working due to height diff
		// await waitUntil(() => {
		// 	categoryScrollTop = this.element.querySelector('#category-container').scrollTop;
		// 	return categoryScrollTop > 0;
		// }, {timeout: 2000});

		// assert.notEqual(categoryScrollTop, 0, 'Active Category scrolled up into view port');
	});

	test('Should search items based on the keyword', async function(assert) {

		await CatalogList.visitDefault();
		await performSearch('Adobe');

		assert.ok(CatalogList.search.clearBtnVisible, 'clear button visible');
		assert.equal(CatalogList.item.count, 5, 'Search Results count Match');

		assert.equal(CatalogList.item.list.objectAt(0).name, MOCK_ITEM_NAMES[0]);
		assert.equal(CatalogList.item.list.objectAt(1).name, MOCK_ITEM_NAMES[1]);
		assert.equal(CatalogList.item.list.objectAt(2).name, MOCK_ITEM_NAMES[2]);
		assert.equal(CatalogList.item.list.objectAt(3).name, MOCK_ITEM_NAMES[3]);
		assert.equal(CatalogList.item.list.objectAt(4).name, MOCK_ITEM_NAMES[4]);

	});


	test('Should search items in the category', async function(assert) {

		await CatalogList.visitITServiceCategory();
		await performSearch('Photoshop');

		assert.ok(CatalogList.search.clearBtnVisible, 'clear button visible');
		assert.equal(CatalogList.item.count, 1, 'Search Results count Match');

		assert.equal(CatalogList.item.list.objectAt(0).name, MOCK_ITEM_NAMES[1]);
	});


	test('Should search items in other categories', async function(assert) {

		const searchTerm = 'Employee';

		await CatalogList.visitITServiceCategory();
		await performSearch(searchTerm);

		assert.ok(CatalogList.search.clearBtnVisible, 'clear button visible');
		assert.notOk(CatalogList.item.emptyStateVisible, 'Empty State should not be visible');

		assert.ok(CatalogList.search.otherResultsTitleVisible, 'Other Results Title Visible');
		assert.ok(CatalogList.search.otherResultsListVisible, 'Other Results List Visible');

		assert.equal(CatalogList.item.count, 3, 'Other Results Count match');

	});

	test('Should show empty state only when no items in any category maches', async function (assert) {

		const searchTerm = 'Random word';
		const emptyTitle = this.intl.t('fs.request_items.catalog_list.no_results.title', {term: searchTerm});

		await CatalogList.visitITServiceCategory();
		await performSearch(searchTerm);

		assert.ok(CatalogList.search.clearBtnVisible, 'clear button visible');
		assert.ok(CatalogList.item.emptyStateVisible, 'Empty State is visible');
		assert.equal(CatalogList.item.emptyStateTitleText, emptyTitle, 'Empty state title match');

		assert.notOk(CatalogList.search.otherResultsTitleVisible, 'Other Results Title not Visible');
		assert.notOk(CatalogList.search.otherResultsListVisible, 'Other Results List not Visible');

	});


	test('Should update search items when category is changed', async function(assert) {
		const searchTerm = 'Adobe';

		await CatalogList.visitDefault();

		await performSearch(searchTerm);

		assert.equal(CatalogList.item.count, 5, 'All Items search Count match');

		await CatalogList.category.facilitiesManagementClick();

		assert.equal(CatalogList.search.value, 'Adobe', 'Search term remains populated');
		assert.ok(CatalogList.search.clearBtnVisible, 'clear button visible');

		assert.equal(CatalogList.item.count, 1, 'Facilities Management search Count match');

		// HR Mangement click
		await CatalogList.category.linkClickable();
		assert.ok(CatalogList.search.otherResultsTitleVisible, 'Other Results Title Visible');

	});


	test('Should show searched items by defualt when loaded via URL Param', async function(assert) {

		await CatalogList.visitAdobeSearch();

		assert.equal(CatalogList.search.value, 'Adobe', 'Search term populated');
		assert.ok(CatalogList.search.clearBtnVisible, 'clear button visible');
		assert.equal(CatalogList.item.count, 5, 'Search Results count Match');

		assert.equal(CatalogList.item.list.objectAt(0).name, MOCK_ITEM_NAMES[0]);
		assert.equal(CatalogList.item.list.objectAt(1).name, MOCK_ITEM_NAMES[1]);
		assert.equal(CatalogList.item.list.objectAt(2).name, MOCK_ITEM_NAMES[2]);
		assert.equal(CatalogList.item.list.objectAt(3).name, MOCK_ITEM_NAMES[3]);
		assert.equal(CatalogList.item.list.objectAt(4).name, MOCK_ITEM_NAMES[4]);

	});


	test('Should search items in other categories when loaded via URL Param', async function(assert) {

		const searchTerm = 'Employee';

		await CatalogList.visitITServiceEmployeeSearch();
		await performSearch(searchTerm);

		assert.ok(CatalogList.search.clearBtnVisible, 'clear button visible');
		assert.notOk(CatalogList.item.emptyStateVisible, 'Empty State should not Visible');

		assert.ok(CatalogList.search.otherResultsTitleVisible, 'Other Results Title Visible');
		assert.ok(CatalogList.search.otherResultsListVisible, 'Other Results List Visible');

		assert.equal(CatalogList.item.count, 3, 'Other Results Count match');

	});


	test('Should clear search items when clear button is clicked', async function(assert) {
		const searchTerm = 'Adobe';
		await CatalogList.visitDefault();
		await performSearch(searchTerm);

		assert.equal(CatalogList.item.count, 5, 'Search Results Rendered');

		await CatalogList.search.clearBtnClickable();

		assert.equal(CatalogList.search.value, '', 'Search term cleared');
		assert.ok(CatalogList.search.clearBtnHidden, 'clear button hidden');

		assert.ok(CatalogList.item.count >= 30, 'Search Results cleared');

	});


	test('Should clear search items when Escape is pressed', async function(assert) {
		const searchTerm = 'Adobe';
		await CatalogList.visitDefault();
		await performSearch(searchTerm);

		assert.equal(CatalogList.item.count, 5, 'Search Results Rendered');

		// key param inside Event is used by ember input helpers
		// Refer: https://github.com/emberjs/ember.js/blob/master/packages/%40ember/-internals/glimmer/lib/components/abstract-input.ts#L150
		await CatalogList.search.keyUp({key: 'Escape'});
		assert.equal(CatalogList.search.value, '', 'Search term cleared');
		assert.ok(CatalogList.search.clearBtnHidden, 'clear button hidden');

		assert.ok(CatalogList.item.count >= 30, 'Search Results cleared');

	});


	test('Should lazy load items on scrolling', async function(assert) {

		await CatalogList.visitDefault();

		let prevCount = CatalogList.item.count;

		let container = this.element.querySelector('.main-container');
		container.scrollTop = container.scrollHeight - 50;

		// Delaying the server response to verify loaders
		this.server.timing = 500;

		await CatalogList.item.scrollList();
		let loader = await find('.infinity-loader');
		await loader?.scrollIntoView();

		assert.ok(CatalogList.item.lazyLoaderExist, 'Loader is displayed');

		await CatalogList.item.lazyLoaderRemoved;
		await waitUntil(() => prevCount < CatalogList.item.count, {timeout: 2000});

		assert.ok(prevCount < CatalogList.item.count, 'items count increased');

	});

});
