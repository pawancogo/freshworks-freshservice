import { assert, module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';

import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';

import CatalogDetail from 'freshservice/tests/pages/components/module-service-request/detail';

import Items from 'freshservice/mirage/fixtures/service-items';
import { nonFormSchemaFields } from 'freshservice/constants/business-rule-executor';
import { deepCloneNestedObject } from 'freshservice/utils/common';

const additionalItemsPO = CatalogDetail.additionalItems;
const PARENT_ITEM_ID = 43;

module('Integration | Component | module-service-request/detail/additional-items/card', function(hooks) {
	setupRenderingTest(hooks);

	hooks.beforeEach(function () {
		this.store = this.owner.lookup('service:store');

		this.store.pushPayload({service_items: [ Items.find((item) => item.id == 30) ]});
		let item = this.store.peekRecord('service-item', 30);
		this.set('item', item);

		let model = this.store.createRecord('service-request', {
			itemId: PARENT_ITEM_ID,
			email: 'sample@freshservice.com'
		});
		this.set('model', model);

	});

	test('it should render the child item details', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems::Card
			@child = {{item}}
			@serviceRequest = {{model}} />`);

		assert.ok(additionalItemsPO.items[0].imgVisible, 'Image should be visible');
		assert.ok(additionalItemsPO.items[0].checkBoxVisible, 'Checkbox should be visible');
		assert.notOk(additionalItemsPO.items[0].priceVisible, 'Adobe Illustrator CC price should be visible');
		assert.equal(additionalItemsPO.items[0].titleText, 'Adobe Illustrator CC', 'Adobe Illustrator CC should match');

	});

	test('it should disable the checkbox for mandatory items', async function() {

		this.item.set('mandatory', true);

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems::Card
			@child = {{item}}
			@serviceRequest = {{model}} />`);

		assert.ok(additionalItemsPO.items[0].isChecked, 'Checkbox should be checked by default');
		assert.ok(additionalItemsPO.items[0].checkBoxDisabled, 'Checkbox should be disabled');

		this.item.set('mandatory', false);

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems::Card
			@child = {{item}}
			@serviceRequest = {{model}} />`);

		assert.notOk(additionalItemsPO.items[0].isChecked, 'Checkbox should not be checked by default');
		assert.notOk(additionalItemsPO.items[0].checkBoxDisabled, 'Checkbox should not be disabled');

	});

	test('it should expand on having errors in the item', async function() {

		this.item.set('mandatory', true);

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems::Card
			@child = {{item}}
			@serviceRequest = {{model}}
			@showErrorMessage = true />`);

		assert.ok(additionalItemsPO.items[0].panelVisible, 'The panel should be expaneded');

		this.item.set('mandatory', false);

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems::Card
			@child = {{item}}
			@serviceRequest = {{model}}
			@showErrorMessage = true />`);

		assert.notOk(additionalItemsPO.items[0].panelVisible, 'The panel should not expaned');

		this.item.set('mandatory', false);

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems::Card
			@child = {{item}}
			@serviceRequest = {{model}}
			@showErrorMessage = false />`);

		assert.notOk(additionalItemsPO.items[0].panelVisible, 'The panel should not be expaneded');

	});

	test('it should expand the child item on clicking the accordion', async function() {

		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems::Card
			@child = {{item}}
			@serviceRequest = {{model}} />`);

		assert.notOk(additionalItemsPO.items[0].panelVisible, 'Item Panel should be hidden by default');

		await additionalItemsPO.items[0].toggleAccordion();
		assert.ok(additionalItemsPO.items[0].panelVisible, 'Item Panel should be displayed on clicking the accordion trigger');

		await additionalItemsPO.items[0].toggleAccordion();
		assert.notOk(additionalItemsPO.items[0].panelVisible, 'Item Panel should be hidden on clicking the accordion trigger');

	});


	test('it should add item in the parent model on checking the checkbox', async function() {

		let brFieldStates = deepCloneNestedObject(nonFormSchemaFields);
		this.set('bundleBrState', { [this.item.formId]: { attachment_ids: brFieldStates.attachment_ids, editable: true}});
		await render(hbs`<ModuleServiceRequest::Detail::AdditionalItems::Card
			@child = {{item}}
			@bundleBRStates    = {{bundleBrState}}
			@serviceRequest = {{model}} />`);

		assert.equal(this.model.childItems.length, 0, 'No child items should be available in the model');

		await additionalItemsPO.items[0].selectItem();
		assert.equal(this.model.childItems.length, 1, 'Child items should be added in the model');

		await additionalItemsPO.items[0].selectItem();
		assert.equal(this.model.childItems.length, 0, 'No child items should be available in the model');

	});


	/*
		Tests:

			2. Cost should be visible only on availability --- ???
			4. Should not render forms if no custom fields are available --- should be part of the "form" component
			7. Verify if the mandatory items's form fields are availble --> Verify for form fields --- ???

	*/


});
