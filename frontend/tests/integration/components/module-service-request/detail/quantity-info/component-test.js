import { assert, module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupTranslations } from "freshservice/tests/lib/intl";

import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';
import Items from 'freshservice/mirage/fixtures/service-items';

/* const ITEM_INFO = {
  id: 1,
  iconDetail: {
    url: 'http://localhost-dev.freshservice.com:4200/a'
  },
  name: 'Adobe Photoshop',
  shortDescription: 'Adobe Photoshop used to edit photos',
  costVisibility: true,
  cost: 1000,
  deliveryTimeVisibility: true,
  deliveryTime: 24,
  description: 'Adobe photoshop detailed description',
  allowQuantity: true
} */

const QtyPo = CatalogDetail.qtyInfo;

// Stub currentAccount service
const TEST_ACCOUNT = {
  currencySymbol: '$'
};

module('Integration | Component | module-service-request/detail/quantity-info', function(hooks) {
  setupRenderingTest(hooks);
  setupTranslations(hooks);

  hooks.beforeEach(function () {
    stubCurrentAccount(TEST_ACCOUNT);
    this.store = this.owner.lookup('service:store');

    let payload = {service_items : Items.filter(item => [4,10].includes(item.id))}

    this.store.pushPayload(payload)
    this.set('item', this.store.peekRecord('service-item', 4));

    let model = this.store.createRecord('service-request', {
      itemId: 1,
      email: 'sample@freshservice.com'
    });
    this.set('model', model);
  });

  test('it should show quantity input options and price when allowed', async function() {

    // this.set('item', ITEM_INFO);

    await render(hbs`<ModuleServiceRequest::Detail::QuantityInfo
      @model={{model}}
      @item={{item}} />`);

    assert.notEqual(QtyPo.qtyTitle, '', 'Quantity title is visble');
    assert.ok(QtyPo.tableBody[0].minusBtnVisible, 'Minus Button Visible');
    assert.ok(QtyPo.tableBody[0].minusBtnDisabled, 'Minus button disabled');
    assert.ok(QtyPo.tableBody[0].plusBtnVisible, 'Plus Button Visible');
    assert.ok(QtyPo.tableBody[0].inpQtyVisible, 'Input Field Visible');

    assert.equal(QtyPo.tableBody[0].priceText, '$ 1000.00', 'Price visible');
    assert.ok(QtyPo.totalCostVisible, 'Total Cost is visible');

  });

  test('it should hide quantity input options when not allowed', async function() {

    // let item = {...ITEM_INFO};

    // item.allowQuantity = false;

    // this.set('item', item);

    this.item.set('allowQuantity', false);

    await render(hbs`<ModuleServiceRequest::Detail::QuantityInfo
      @model={{model}}
      @item={{item}} />`);

    assert.equal(QtyPo.qtyTitle, '', 'Quantity title is hidden');
    assert.notOk(QtyPo.tableBody[0].minusBtnVisible, 'Minus Button hidden');
    assert.notOk(QtyPo.tableBody[0].plusBtnVisible, 'Plus Button hidden');
    assert.notOk(QtyPo.tableBody[0].inpQtyVisible, 'Input field hidden');

  });


  test('it should hide price when cost visibility is not allowed', async function() {

    // let item = { ...ITEM_INFO };

    // item.costVisibility = false;

    // this.set('item', item);

    this.item.set('costVisibility', false);

    await render(hbs`<ModuleServiceRequest::Detail::QuantityInfo
      @model={{model}}
      @item={{item}} />`);

    assert.equal(QtyPo.tableBody[0].priceText, '', 'Price is not visible');
    assert.notOk(QtyPo.totalCostVisible, 'Total Cost is not visible');

  });

  test('it should update price and total cost on quantity update', async function() {

    // this.set('item', ITEM_INFO);

    await render(hbs`<ModuleServiceRequest::Detail::QuantityInfo
      @model={{model}}
      @item={{item}} />`);

    await QtyPo.tableBody[0].fillQty(2);

    assert.notOk(QtyPo.tableBody[0].minusBtnDisabled, 'Minus button not disabled');
    assert.equal(QtyPo.tableBody[0].priceText, '$ 1000.00', 'Price match for qty - 2');
    assert.equal(QtyPo.totalCostText, '$ 2000.00', 'Total Cost match for qty - 2');

    await QtyPo.tableBody[0].fillQty(4);

    assert.equal(QtyPo.tableBody[0].priceText, '$ 1000.00', 'Price match for qty - 4');
    assert.equal(QtyPo.totalCostText, '$ 4000.00', 'Total Cost match for qty - 4');

    await QtyPo.tableBody[0].fillQty(1);

    assert.equal(QtyPo.tableBody[0].priceText, '$ 1000.00', 'Price match for qty - 1');
    assert.equal(QtyPo.totalCostText, '$ 1000.00', 'Total Cost match for qty - 1');

  });


  test('it should update quantity using the incremental buttons', async function() {
    // this.set('item', ITEM_INFO);

    await render(hbs`<ModuleServiceRequest::Detail::QuantityInfo
      @model={{model}}
      @item={{item}} />`);


    assert.equal(QtyPo.tableBody[0].qtyValue, 1, 'Default quantity should be 1');
    assert.ok(QtyPo.tableBody[0].minusBtnDisabled, 'Minus button should be disabled');

    await QtyPo.tableBody[0].plusBtnClickable();
    assert.equal(QtyPo.tableBody[0].qtyValue, 2, 'Quantity should increase to 2');
    assert.notOk(QtyPo.tableBody[0].minusBtnDisabled, 'Minus button should be enabled');

    await QtyPo.tableBody[0].minusBtnClickable();
    assert.equal(QtyPo.tableBody[0].qtyValue, 1, 'Quantity should be reduced to 1');
    assert.ok(QtyPo.tableBody[0].minusBtnDisabled, 'Minus button should be disabled back');

  });

  test('it should validate the quantity to be a min of one', async function() {

    await render(hbs`<ModuleServiceRequest::Detail::QuantityInfo
      @model={{model}}
      @item={{item}} />`);

    assert.equal(QtyPo.tableBody[0].qtyValue, 1, 'Default quantity should be 1');

    await QtyPo.tableBody[0].fillQty(0);
    await QtyPo.tableBody[0].blurQty();
    assert.equal(QtyPo.tableBody[0].qtyValue, 1, 'Quantity value should move back to 1');

  });

  test('it should validate the quantities for child items too', async function() {

    this.store.pushPayload({service_items : [Items.find(item => item.id == 12)]})
    this.item.childItems.addObject(this.store.peekRecord('service-item', 12));

    await render(hbs`<ModuleServiceRequest::Detail::QuantityInfo
      @model={{model}}
      @item={{item}} />`);

    assert.equal(QtyPo.tableBody.length, 1);

    // The store is not having the child item data in Service Item!!!
    this.model.childItems.addObject(this.store.createFragment('fragments/service-request/child-item', { service_item_id: '12' }));

    await render(hbs`<ModuleServiceRequest::Detail::QuantityInfo
      @model={{model}}
      @item={{item}} />`);

    assert.equal(QtyPo.tableBody.length, 2);

  });

  test('it should validate the quantity to be a max', async function() {

    await render(hbs`<ModuleServiceRequest::Detail::QuantityInfo
      @model={{model}}
      @item={{item}} />`);

    await QtyPo.tableBody[0].fillQty(1000000000);
    await QtyPo.tableBody[0].blurQty();
    assert.equal(QtyPo.tableBody[0].qtyValue, 999999999, 'Quantity value should be a max of to 999999999');
  });

});
