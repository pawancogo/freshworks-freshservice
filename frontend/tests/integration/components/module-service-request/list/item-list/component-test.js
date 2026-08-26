import { set } from '@ember/object';
import { module, test } from 'qunit';

import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

import CatalogList from 'freshservice/tests/pages/components/module-service-request/list';

const TEST_ACCOUNT_STUB = { currencySymbol: '$' };

const MOCK_ITEMS = {
  service_items: [{
      id: 1,
      name: 'Sample Service Item 1',
      delivery_time: 24,
      delivery_time_visibility: true,
      cost: 100,
      cost_visibility: true
    },
    {
      id: 2,
      name: 'Sample Service Item 2',
      delivery_time: null,
      delivery_time_visibility: true,
      cost: null,
      cost_visibility: true
    },
    {
      id: 3,
      name: 'Sample Service Item 3',
      delivery_time: 24,
      delivery_time_visibility: false,
      cost: 100,
      cost_visibility: false
    }
  ]
};

module('Integration | Component | module-service-request/catalog-list/items-list', function(hooks) {
  setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(async function() {
		set(this, 'store', this.owner.lookup('service:store'));
		this.store.pushPayload(MOCK_ITEMS);
		set(this, 'items', this.store.peekAll('service-item'));
	});

	hooks.after(function () {
		this.owner.destroy('service:store');
	});


	test('Should render all the items passed', async function(assert) {

		await render(hbs`<ModuleServiceRequest::List::ItemList @items={{items}} />`);

		assert.equal(CatalogList.item.count, MOCK_ITEMS.service_items.length, 'Number of items matches');
		assert.equal(CatalogList.item.itemName, MOCK_ITEMS.service_items[0].name, 'Item name displayed');
  });


	test('Should show and hide delivery info', async function(assert) {

		await render(hbs`<ModuleServiceRequest::List::ItemList @items={{items}} />`);

		assert.equal(CatalogList.item.deliveryText1, `24 ${this.intl.t('fs.common.date.hours_short')}`, 'Delivery Info is displayed');
		assert.equal(CatalogList.item.deliveryText2, '', 'Delivery Info is not displayed');
		assert.equal(CatalogList.item.deliveryText3, '', 'Delivery Info is not displayed');

		assert.equal(CatalogList.item.emptyHyphenText1, '', 'Hyphen is not displayed');
  });

	test('Should show and hide cost info', async function(assert) {
		const currentAccount = this.owner.lookup('service:current-account');
		stubCurrentAccount(TEST_ACCOUNT_STUB);

		await render(hbs`
			<ModuleServiceRequest::List::ItemList
				@items   = {{items}} />`);

		assert.equal(CatalogList.item.costText1, `${currentAccount.currencySymbol} 100`, 'Cost Info is displayed');
		assert.ok(CatalogList.item.cost2Hidden, 'Cost Info is not displayed');
		assert.ok(CatalogList.item.cost3Hidden, 'Cost Info is not displayed');

		assert.equal(CatalogList.item.emptyHyphenText1, '', 'Hyphen is not displayed');
  });


	test('Should show empty hiphen when cost and delivery info not available', async function(assert) {
		await render(hbs`<ModuleServiceRequest::List::ItemList @items={{items}} />`);

		assert.equal(CatalogList.item.attributesText, '--', 'Empty hypen is displayed');
  });


	test('Should render title of the list', async function(assert) {
		const titleText = 'Item list Heading';
		const titleId = 'item-title-id';

		set(this, 'titleText', titleText);
		set(this, 'titleId', titleId);

		await render(hbs`
			<ModuleServiceRequest::List::ItemList
				@items   		= {{items}}
				@showTitle	=	{{true}}
				@title   		= {{titleText}}
				@titleId 		= {{titleId}} />`);

		assert.ok(CatalogList.item.isTitleIdAvailable, 'Title ID rendered');
		assert.equal(CatalogList.item.titleText, titleText, 'Title text rendered');
		assert.equal(CatalogList.item.listLabel, titleId, 'List label matches');
  });

	test('Should render empty state if no items present and block available', async function(assert) {

		const emptyText = 'empty state content';
		set(this, 'emptyText', emptyText);
		set(this, 'items', []);

		await render(hbs`
			<ModuleServiceRequest::List::ItemList @items={{items}} as |list|>
				<list.emptyState><h2>{{emptyText}}</h2></list.emptyState>
			</ModuleServiceRequest::List::ItemList>`);

		assert.ok(CatalogList.item.emptyStateVisible, 'Empty state is visible');
		assert.equal(CatalogList.item.emptyStateText, emptyText, 'Empty state text matches');
  });
});
