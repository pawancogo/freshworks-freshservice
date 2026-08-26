import { assert, module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';

const ITEM_INFO = {
	iconDetail: {
		url: 'http://localhost-dev.freshservice.com:4200/a'
	},
	name: 'Adobe Photoshop',
	shortDescription: 'Adobe Photoshop used to edit photos',
	costVisibility: true,
	cost: 1000,
	deliveryTimeVisibility: true,
	deliveryTime: 24,
	description: 'Adobe photoshop detailed description'
}

module('Integration | Component | module-service-request/detail/item-info', function(hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	test('it should show item name, short description and image', async function() {

		this.set('item', ITEM_INFO);

		await render(hbs`<ModuleServiceRequest::Detail::ItemInfo
			@item = {{item}}
			/>`);

		assert.equal(CatalogDetail.itemInfo.title, ITEM_INFO.name, 'Item name text match');
		assert.equal(CatalogDetail.itemInfo.shortDesc, ITEM_INFO.shortDescription, 'Item short description text match');
		assert.equal(CatalogDetail.itemInfo.imgHref, ITEM_INFO.iconDetail.url, 'Item image src match');
		assert.equal(CatalogDetail.itemInfo.descText, ITEM_INFO.description, 'Item description content match');

	});


	test('it should show cost and delivery info when visibility is available', async function() {

		this.set('item', ITEM_INFO);
		this.set('currency', '$');

		await render(hbs`<ModuleServiceRequest::Detail::ItemInfo
			@item = {{item}}
			@currencySymbol = {{currency}}
			/>`);

		assert.ok(CatalogDetail.itemInfo.costVisible, 'cost is be visible');
		assert.ok(CatalogDetail.itemInfo.deliveryVisible, 'Delivery time is visible');

		assert.equal(CatalogDetail.itemInfo.costText, `$ ${ITEM_INFO.cost}.00`, 'cost available with the proper format');
		assert.ok(CatalogDetail.itemInfo.deliveryText(ITEM_INFO.deliveryTime), 'Delivery text available');

	});

	test('it should hide cost and delivery info when visibility is not available', async function() {

		let item = {...ITEM_INFO};

		item.deliveryTimeVisibility = false;
		item.costVisibility = false;

		this.set('item', item);

		await render(hbs`<ModuleServiceRequest::Detail::ItemInfo
			@item = {{item}}
			/>`);

		assert.notOk(CatalogDetail.itemInfo.costVisible, 'cost is hidden');
		assert.notOk(CatalogDetail.itemInfo.deliveryVisible, 'Delivery time is hidden');

	});

});
