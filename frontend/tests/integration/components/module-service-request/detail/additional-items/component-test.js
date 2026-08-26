import { assert, module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';

import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import Items from 'freshservice/mirage/fixtures/service-items';

const additionalItemsPO = CatalogDetail.additionalItems;
const PARENT_ITEM_ID = 43; // All Adobe Bundles
const LARGE_PARENT_ITEM_ID = 152;
const ITEM_WITH_FIELDS = 117;

module('Integration | Component | module-service-request/detail/additional-items', function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {

		this.server.loadFixtures('service-items');
		this.store = this.owner.lookup('service:store');

		this.store.pushPayload({service_items: Items});
		let parentItem = this.store.peekRecord('service-item', PARENT_ITEM_ID);
		let largeParentItem = this.store.peekRecord('service-item', LARGE_PARENT_ITEM_ID);
		let itemWithFields = this.store.peekRecord('service-item', ITEM_WITH_FIELDS);
		let allItems = this.store.peekAll('service-item');
		let childItems = allItems.filter(item => item.name.includes('Adobe') && !item.isBundle);
		parentItem.childItems.addObjects(childItems);

		this.set('parentItem', parentItem);
		this.set('largeParentItem', largeParentItem);
		this.set('itemWithFields', itemWithFields);
		this.set('updateBundleStatusHandler', () => {});

		let model = this.store.createRecord('service-request', {
			itemId: PARENT_ITEM_ID,
			email: 'sample@freshservice.com'
		});
		this.set('model', model);

		let largeParentModel = this.store.createRecord('service-request', {
			itemId: LARGE_PARENT_ITEM_ID,
			email: 'sample@freshservice.com'
		});
		this.set('largeParentModel', largeParentModel);

		let itemWithFieldsModel = this.store.createRecord('service-request', {
			itemId: ITEM_WITH_FIELDS,
			email: 'sample@freshservice.com'
		});
		this.set('itemWithFieldsModel', itemWithFieldsModel);

		// eslint-disable-next-line ember/no-private-routing-service
		this.router = this.owner.lookup('router:main');
		this.router.location = {
			getURL: () => '',
			onUpdateURL : () => {}
		}
		this.router.setupRouter();

	});

	test('it should render all the additional items', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{parentItem}}
			@serviceRequest = {{model}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		assert.ok(additionalItemsPO.containerVisible, 'Additional Items container should be visible');
		assert.ok(additionalItemsPO.items.length === this.parentItem.childItems.length, 'No of visible additional items should match the number of child items for the item');

		// Image visible
		assert.ok(additionalItemsPO.items[0].imgVisible, 'Image should be visible');
		assert.ok(additionalItemsPO.items[1].imgVisible, 'Image should be visible');
		assert.ok(additionalItemsPO.items[2].imgVisible, 'Image should be visible');

		// Checkbox visible
		assert.ok(additionalItemsPO.items[0].checkBoxVisible, 'Checkbox should be visible');
		assert.ok(additionalItemsPO.items[1].checkBoxVisible, 'Checkbox should be visible');
		assert.ok(additionalItemsPO.items[2].checkBoxVisible, 'Checkbox should be visible');

		// Name Visible and matches
		assert.notOk(additionalItemsPO.items[0].priceVisible, 'Adobe Illustrator CC price should be visible');
		assert.ok(additionalItemsPO.items[1].priceVisible, 'Adobe Photoshop CS6 price should be visible');
		assert.notOk(additionalItemsPO.items[2].priceVisible, 'Adobe Premiere Pro CC price should be visible');

		// Price visible
		assert.equal(additionalItemsPO.items[0].titleText, 'Adobe Illustrator CC', 'Adobe Illustrator CC should match');
		assert.equal(additionalItemsPO.items[1].titleText, 'Adobe Photoshop CS6', 'Adobe Photoshop CS6 should match');
		assert.equal(additionalItemsPO.items[2].titleText, 'Adobe Premiere Pro CC', 'Adobe Premiere Pro CC should match');

	});

	test('it should expand the mandatory items by default', async function() {

		let parentItem = this.parentItem;
		parentItem.childItems.firstObject.set('mandatory', true);
		this.set('parentItem', parentItem);

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{parentItem}}
			@serviceRequest = {{model}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		assert.ok(additionalItemsPO.items[0].isChecked, 'Checkbox should be checked by default');
		assert.ok(additionalItemsPO.items[0].checkBoxDisabled, 'Checkbox should be disabled by default');
		assert.ok(additionalItemsPO.items[0].panelVisible, 'Mandatory Item Panel should be Visible by default');

		assert.notOk(additionalItemsPO.items[1].isChecked, 'Checkbox should be unchecked by default');
		assert.notOk(additionalItemsPO.items[1].checkBoxDisabled, 'Checkbox should be enabled by default');
		assert.notOk(additionalItemsPO.items[1].panelVisible, 'Non mandatory Item Panel should be hidden by default');

		assert.notOk(additionalItemsPO.items[2].isChecked, 'Checkbox should be unchecked by default');
		assert.notOk(additionalItemsPO.items[2].checkBoxDisabled, 'Checkbox should be enabled by default');
		assert.notOk(additionalItemsPO.items[2].panelVisible, 'Non mandatory Item Panel should be hidden by default');

	});

	test('it should render all the the fields inside additional item on expanded', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{itemWithFields}}
			@serviceRequest = {{itemWithFieldsModel}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		let childItem = CatalogDetail.additionalItems.items[0];

		await childItem.toggleAccordion();
		let childFieldsLength = additionalItemsPO.items[0].customFields.length;
		let originalFieldsLength = childFieldsLength;

		await childItem.toggleAccordion();
		childFieldsLength = additionalItemsPO.items[0].customFields.length;
		assert.equal(childFieldsLength, 0, 'No of fields should be 0');

		await childItem.toggleAccordion();
		childFieldsLength = additionalItemsPO.items[0].customFields.length;
		assert.equal(childFieldsLength, originalFieldsLength, 'No of fields should be greater than 0');

	});

	test('it should pagination if the number of child items are more than 30', async function() {

		let parentItem = this.parentItem;
		parentItem.childItems.clear();
		this.set('parentItem', parentItem);

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{parentItem}}
			@serviceRequest = {{model}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		assert.ok(additionalItemsPO.items.length === 30, 'First page should have only 30 items')
		assert.ok(additionalItemsPO.btnViewMoreVisible, 'View more button should be visible');

		await additionalItemsPO.clickViewMore();
		await additionalItemsPO.clickViewMore();

		assert.notOk(additionalItemsPO.btnViewMoreVisible, 'View more button should be hidden');
		assert.ok(additionalItemsPO.items.length > 30, 'Page should have more than 30 items');

	});

	test('it should show search textbox if the child items is more than 50', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{largeParentItem}}
			@serviceRequest = {{largeParentModel}}
			@showMandatoryChildError = {{false}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		assert.ok(additionalItemsPO.search.textBoxVisible, 'Search text box should be visible');

	});


	test('it should show search results for the given term replacing the original content', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{largeParentItem}}
			@serviceRequest = {{largeParentModel}}
			@showMandatoryChildError = {{false}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		assert.ok(additionalItemsPO.search.textBoxVisible, 'Search text box should be visible');

		await additionalItemsPO.search.fillSearch('short');
		await additionalItemsPO.search.keyUp({code: 'Enter'});

		assert.ok(additionalItemsPO.items.length === 5, 'No of visible additional items should match the number of child items resulted');
		assert.ok(additionalItemsPO.search.clearBtnVisible, 'Clear btn should be visible');

	});

	test('it should show default content on clearing the search', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{largeParentItem}}
			@serviceRequest = {{largeParentModel}}
			@showMandatoryChildError = {{false}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		assert.ok(additionalItemsPO.search.textBoxVisible, 'Search text box should be visible');

		await additionalItemsPO.search.fillSearch('short');
		await additionalItemsPO.search.keyUp({code: 'Enter'});

		assert.ok(additionalItemsPO.items.length === 5, 'No of visible additional items should match the number of child items resulted');
		assert.ok(additionalItemsPO.search.clearBtnVisible, 'Clear btn should be visible');

		await additionalItemsPO.search.clickBtnClear();

		assert.notOk(additionalItemsPO.search.textBoxValue.length, 'Search Textbox empty');
		assert.ok(additionalItemsPO.items.length === 30, 'showing default additional items');

	});

	test('it should show selected items at the top when searching', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{largeParentItem}}
			@serviceRequest = {{largeParentModel}}
			@showMandatoryChildError = {{false}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		await additionalItemsPO.items[3].selectItem();
		let selectedItemName = additionalItemsPO.items[3].titleText;

		await additionalItemsPO.search.fillSearch('short');
		await additionalItemsPO.search.keyUp({code: 'Enter'});

		assert.ok(additionalItemsPO.items.length === 6, 'Result with the selected item');
		assert.equal(additionalItemsPO.items[0].titleText, selectedItemName, 'Selected Item is at top');
		assert.ok(additionalItemsPO.items[0].isChecked, 'first item is selected');

	});

	test('it should show toggle all selected items at the top', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{largeParentItem}}
			@serviceRequest = {{largeParentModel}}
			@showMandatoryChildError = {{false}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		await additionalItemsPO.items[3].selectItem();
		await additionalItemsPO.items[4].selectItem();
		await additionalItemsPO.items[5].selectItem();
		await additionalItemsPO.items[6].selectItem();
		let selectedItemNames = [];
		selectedItemNames.push(additionalItemsPO.items[3].titleText);
		selectedItemNames.push(additionalItemsPO.items[4].titleText);
		selectedItemNames.push(additionalItemsPO.items[5].titleText);
		selectedItemNames.push(additionalItemsPO.items[6].titleText);

		await additionalItemsPO.search.fillSearch('short');
		await additionalItemsPO.search.keyUp({code: 'Enter'});

		assert.ok(additionalItemsPO.items.length === 8, 'Results with the three selected item');
		assert.ok(additionalItemsPO.search.btnSelectedItemsVisible, 'Show all selected items btn visible');

		await additionalItemsPO.search.clickBtnSelectedItems();
		assert.ok(additionalItemsPO.items.length === 9, 'Results with all selected item');
		assert.notOk(additionalItemsPO.search.btnSelectedItemsVisible, 'Show all selected items btn is hidden');

	});

	test('it should show all selected items at the top after clearing the search', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{largeParentItem}}
			@serviceRequest = {{largeParentModel}}
			@showMandatoryChildError = {{false}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		await additionalItemsPO.search.fillSearch('short');
		await additionalItemsPO.search.keyUp({code: 'Enter'});

		assert.ok(additionalItemsPO.items.length === 5, 'Search results for the term');

		await additionalItemsPO.items[3].selectItem();
		let selectedItemNames = additionalItemsPO.items[3].titleText;

		await additionalItemsPO.search.clickBtnClear();

		assert.ok(additionalItemsPO.items.length === 31, 'Results with selected item from search should also retain');
		assert.equal(additionalItemsPO.items[0].titleText, selectedItemNames, 'Selected item from search should match');

	});

	test('it should show paginate search results', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{largeParentItem}}
			@serviceRequest = {{largeParentModel}}
			@showMandatoryChildError = {{false}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		await additionalItemsPO.search.fillSearch('long');
		await additionalItemsPO.search.keyUp({code: 'Enter'});

		assert.ok(additionalItemsPO.items.length === 30, 'Search results displayed');
		assert.ok(additionalItemsPO.btnViewMoreVisible, 'View more button should be visible');

		await additionalItemsPO.clickViewMore();

		assert.notOk(additionalItemsPO.btnViewMoreVisible, 'View more button should be hidden');
		assert.ok(additionalItemsPO.items.length > 30, 'Page should have more than 30 items');
		assert.ok(additionalItemsPO.items[31].titleText.indexOf('long') >= 0, 'Search results displayed is the second page');

	});

	test('it should render all the the fields inside additional item on expanded in preview mode', async function() {
		// eslint-disable-next-line ember/no-private-routing-service
		this.router = this.owner.lookup('router:main');
		this.router.location = {
			getURL: () => '/preview?preview=true&lang=en',
			onUpdateURL : () => {}
		}
		this.router.setupRouter();
		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems
			@item  = {{itemWithFields}}
			@serviceRequest = {{itemWithFieldsModel}}
			@updateBundleStatus = {{updateBundleStatusHandler}} />`);

		let childItem = CatalogDetail.additionalItems.items[0];

		await childItem.toggleAccordion();
		let childFieldsLength = additionalItemsPO.items[0].customFields.length;

		await childItem.toggleAccordion();
		childFieldsLength = additionalItemsPO.items[0].customFields.length;
		assert.equal(childFieldsLength, 0, 'No of fields should be 0');
	});
});
