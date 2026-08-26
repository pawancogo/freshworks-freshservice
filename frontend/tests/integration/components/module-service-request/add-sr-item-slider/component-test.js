import { module, test } from 'qunit';
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from "freshservice/tests/lib/intl";
import { setupMirage } from 'ember-cli-mirage/test-support';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { stubCurrentUser } from "freshservice/tests/lib/stub-current-user";
import { set } from '@ember/object';

import AddItemChildSlider from 'freshservice/tests/pages/components/module-service-request/add-item-in-slider';

const TEST_USER = {
	userEmail: 'sample@freshservice.com'
}

module('Integration | Component | module-service-request | add-sr-item-slider', async function(hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		this.server.loadFixtures('service-categories');
		this.server.loadFixtures('service-items');
		this.server.loadFixtures('tickets');

		this.store = this.owner.lookup('service:store');
		
		stubCurrentUser(TEST_USER);

		set(this, 'store', this.owner.lookup('service:store'));
		const serviceRequest = this.store.findRecord('ticket', 12);
		this.set('model', serviceRequest);

		this.set('mockFunction', () => {});
	});

	hooks.afterEach(function() {
		this.owner.destroy('service:store');
	});

	async function renderReqItemSlider() {
		await render(hbs`<ModuleServiceRequest::AddSrItemSlider
				@showAddItemModal				=	{{true}}
				@model									=	{{this.model}}
				@isAddItemRequest				=	{{true}}
				@isAddChildSRRequest		=	{{false}}
				@onCancel								=	{{this.mockFunction}}
			/>
		`);
	}

	async function renderAddChildSRSlider() {
		await render(hbs`<ModuleServiceRequest::AddSrItemSlider
			@showAddItemModal				=	{{true}}
			@model									=	{{this.model}}
			@onCancel								=	{{this.mockFunction}}
			@associateChildTickets	=	{{this.mockFunction}}
			@isAddItemRequest				=	{{false}}
			@isAddChildSRRequest		=	{{true}}
			@newChildSR							=	{{true}}
			@setNewChildSR					=	{{this.mockFunction}}
		/>
		`);
	}

	test('it should show the option to create new or associate existing SR toggle section for add SR child mode', async function(assert) {
		//arrange
		await renderAddChildSRSlider();

		//assert
		assert.ok(AddItemChildSlider.addSRChild.toggleBtnsVisble ,'create new or associate existing SR toggle section visible');
	});

	test('it should not show the option to create new or associate existing SR toggle section for add item mode', async function(assert) {
		//arrange
		await renderReqItemSlider();

		//assert
		assert.notOk(AddItemChildSlider.addSRChild.toggleBtnsVisble ,'create new or associate existing SR toggle section not visible');
	});
	
	test('it should show list of catalog items', async function(assert) {
		
		//arrange
		await renderReqItemSlider();

		//assert
		assert.ok(AddItemChildSlider.addReqItem.noOfServiceItemsListed > 1, 'catalog items listed');
	});
	
	test('it should not show bundle items in add item mode', async function(assert) {
		//arrange
		await renderReqItemSlider();

		//assert
		assert.notOk(AddItemChildSlider.bundleItemVisible, 'Bundle item not listed');
	});

	test('it should show bundle items but not bundle with child create in add SR child mode', async function(assert) {
		//arrange
		await renderAddChildSRSlider();

		//assert
		assert.ok(AddItemChildSlider.bundleItemVisible, 'Bundle item listed');
		assert.notOk(AddItemChildSlider.createChildItemVisible, 'Bundle item with create child option not visible');
	});

	test('it should show form with SI details on clicking from list section', async function(assert) {
		//arrange
		await renderReqItemSlider();

		//Act
		await AddItemChildSlider.addReqItem.adobeCardClick();

		//assert
		assert.ok(AddItemChildSlider.itemDetailVisible, 'Item detail visible');
	});

});
