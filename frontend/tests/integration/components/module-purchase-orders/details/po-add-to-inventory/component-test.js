import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import spyFlashMessage from 'freshservice/tests/lib/spy-flash-message';
import INVENTORY_FIELDS from 'freshservice/mirage/fixtures/po-inventory-fields';
import GROUP_FIXTURES from 'freshservice/mirage/fixtures/autocomplete-groups';
import INVENTORY_PRODUCTS from 'freshservice/mirage/fixtures/po-inventory-products';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import AddToInventoryPage from 'freshservice/tests/pages/components/module-purchase-orders/details/po-add-to-inventory';
import workspaceListData from 'freshservice/mirage/fixtures/workspaces/list';

const MOCK_DATA = {
	purchaseOrderIds: [41],
	workspaceIds: [8, 11],
}

const TEST_ACCOUNT = {
	currencySymbol: '$',
	isMultiWorkspaceMode: true,
};

const TEST_USER = {
	privileges: ['create_and_edit_purchase_orders', 'delete_purchase_orders'],
	userData: {
		privileged_workspaces: {
			view_ci: MOCK_DATA.workspaceIds,
		},
	},
};

async function renderComponent(thisRef) {
	const purchaseOrder = await thisRef.store.findRecord('purchaseOrder', MOCK_DATA.purchaseOrderIds[0]);

	setProperties(thisRef, { purchaseOrder });
	await render(hbs`<ModulePurchaseOrders::Details::PoAddToInventory @purchaseOrder={{this.purchaseOrder}}/>`);
}

module('Integration | Component | module-purchase-orders | details | add-to-inventory', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
			fs: {
					validation: {
							field_required: "This field is required.",
					}
			}
	});

	hooks.beforeEach(async function () {
		stubCurrentAccount({
			isMultiWorkspace: false
		});
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			momentService: this.owner.lookup('service:moment'),
			sinon: getSinonContext(),
			fetch: this.owner.lookup('service:fetch'),
		});
		await this.store.pushPayload({ 'workspaces': [...workspaceListData.workspaces] });

		this.server.get('/api/_/asset_types/:id/fields', (schema, request) => {
			const product = INVENTORY_PRODUCTS.find(({ asset_type_id }) => asset_type_id === +request.params.id);
			return {
					asset_type_fields: product.asset_type === 'hardware' ? INVENTORY_FIELDS.hardwares : INVENTORY_FIELDS.consumables,
			};
		});
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render Inventory section with initial elements', async function (assert) {
		await renderComponent(this);

		assert.ok(AddToInventoryPage.isAddToInventoryBtnVisible, "Add to inventory button was visible");
		assert.notOk(AddToInventoryPage.inventoryModal.isVisible, "Inventory modal was not visible");

		await AddToInventoryPage.openInventoryModal();

		assert.ok(AddToInventoryPage.inventoryModal.isVisible, "Inventory modal was visible");
		assert.equal(
			AddToInventoryPage.inventoryModal.headingText,
			this.intl.t('fs.purchase_orders.details.add_to_inventory'),
			"Modal heading text should match",
		);
		assert.equal(
			AddToInventoryPage.inventoryModal.subHeadingText,
			this.intl.t('fs.purchase_orders.details.ati_tab.sub_header'),
			"Modal sub-heading text should match",
		);
		assert.equal(
			AddToInventoryPage.inventoryModal.productCards.length,
			INVENTORY_PRODUCTS.length,
			"Products count should match",
		);
	});

	test('Should render inventory modal with proper product card', async function (assert) {
		await renderComponent(this);

		await AddToInventoryPage.openInventoryModal();

		const EXPECTED_CARD_DATA = {
			name: INVENTORY_PRODUCTS[0].name,
			status: this.intl.t(`fs.purchase_orders.details.ati_tab.status_map.${INVENTORY_PRODUCTS[0].status}`),
			count: `${INVENTORY_PRODUCTS[0].associated_assets_count}/${INVENTORY_PRODUCTS[0].total_count} ${this.intl.t('fs.purchase_orders.details.ati_tab.added_to_inventory')}`,
		}
		const { name, status, count } = AddToInventoryPage.inventoryModal.productCards[0];
		const renderedCardData = { name, status, count };
		assert.deepEqual(renderedCardData, EXPECTED_CARD_DATA, "Card details should match");
	});

	test('Should check the navigation between product list, product detail & asset list form', async function (assert) {
		stubCurrentAccount({
			isMultiWorkspaceMode: false
		});
		await renderComponent(this);

		await AddToInventoryPage.openInventoryModal();

		await AddToInventoryPage.inventoryModal.productCards[0].click();
		await AddToInventoryPage.inventoryModal.productDetailForm.fillAssetNamePrefix('pre_');
		await FormFields.autocompleteSelectMultiple('user_id', 'random', '0');
		await FormFields.autocompleteSelectMultiple('group_id', 'random', '0');
		await FormFields.autocompleteSelectMultiple('customField.lf_lookup_of_location_3', 'india', '0');

		await AddToInventoryPage.inventoryModal.moveToAssetDetailsForm();

		assert.ok(AddToInventoryPage.inventoryModal.assetListForm.isVisible, "Asset list form was visible");
		await AddToInventoryPage.inventoryModal.backToProductDetail();
		assert.ok(AddToInventoryPage.inventoryModal.productDetailForm.isVisible, "Product details form was visible");
		await AddToInventoryPage.inventoryModal.backToProductList();
		assert.ok(AddToInventoryPage.inventoryModal.productCards.length > 0, "product list was visible");
	});

	test('Should show validation error for hardware asset list', async function (assert) {

		stubCurrentAccount({
			isSingleWsMode: true,
			isMultiWorkspaceMode: false
		});
		const errorFlash = spyFlashMessage('danger');
		const warningFlash = spyFlashMessage('warning');
		await renderComponent(this);

		await AddToInventoryPage.openInventoryModal();
		await AddToInventoryPage.inventoryModal.productCards[0].click();

		await AddToInventoryPage.inventoryModal.fillAssetCount('2');
		await AddToInventoryPage.inventoryModal.productDetailForm.fillAssetNamePrefix('pre_');
		await FormFields.autocompleteSelectMultiple('user_id', 'random', '0');
		await FormFields.autocompleteSelectMultiple('group_id', 'random', '0');
		await FormFields.autocompleteSelectMultiple('customField.lf_lookup_of_location_3', 'india', '0');

		await AddToInventoryPage.inventoryModal.moveToAssetDetailsForm();

		await AddToInventoryPage.inventoryModal.assetListForm.assetRows[0].cells[0].fillInputValue('');

		await AddToInventoryPage.inventoryModal.submitAssets();
		assert.equal(
			AddToInventoryPage.inventoryModal.assetListForm.assetRows[0].cells[0].errorMessage,
			this.intl.t('fs.validation.field_required'),
			"Error should be displayed for asset prefix field",
		);

		await AddToInventoryPage.inventoryModal.assetListForm.assetRows[0].cells[0].fillInputValue('pre_1');

		this.server.post('/api/_/purchase_orders/:id/add_assets', { errors: [] }, 500);
		await AddToInventoryPage.inventoryModal.submitAssets();
		assert.equal(
			errorFlash.getCall(0).firstArg,
			this.intl.t('fs.errors.something_went_wrong'),
			"Error flash was called once for 500 error",
		);

		this.server.post('/api/_/purchase_orders/:id/add_assets', { errors: [{ status: '403' }] }, 403);
		await AddToInventoryPage.inventoryModal.submitAssets();
		assert.equal(
			warningFlash.getCall(0).firstArg,
			this.intl.t('fs.errors.not_allowed'),
			"Error flash was called once for 403 error",
		);

		this.server.post('/api/_/purchase_orders/:id/add_assets', {
			errors: [{
				field: 'purchase_order_asset-0-asset_tag',
				code: 'invalid_value'
			}, {
				field: 'duplicate-serial_number',
				code: 'invalid_value'
			}],
		}, 400);
		await AddToInventoryPage.inventoryModal.submitAssets();
		assert.equal(
			AddToInventoryPage.inventoryModal.assetListForm.assetRows[0].cells[2].errorMessage,
			this.intl.t('fs.purchase_orders.details.ati_tab.form.existing_value_msg'),
			"Error should be displayed for first asset asset_tag",
		);
		assert.equal(
			AddToInventoryPage.inventoryModal.assetListForm.assetRows[1].cells[1].errorMessage,
			this.intl.t('fs.purchase_orders.details.ati_tab.form.existing_value_msg'),
			"Error should be displayed for second asset serial_number",
		);

		await AddToInventoryPage.closeInventoryModal();
	});


	test('Should submit inventory form for Hardware assets', async function (assert) {
		this.server.db.purchaseOrders.update(MOCK_DATA.purchaseOrderIds[0], { workspace_id: MOCK_DATA.workspaceIds[0] });

		const successFlash = spyFlashMessage('success');
		const locations = [{ id: 1000189554, name: 'India' }];
		this.server.get('/api/_/locations/search', ({ locations }));
		const mockRequest = this.sinon.fake(() => ({
			purchase_order: this.server.db.purchaseOrders[0],
			meta: { actions: [], next_eligible: [] },
		}));
		this.server.post('/api/_/purchase_orders/:id/add_assets', mockRequest);

		stubCurrentUser(TEST_USER);
		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent(this);

		await AddToInventoryPage.openInventoryModal();
		await AddToInventoryPage.inventoryModal.productCards[0].click();

		const addAssetCount = 2, namePrefix = 'pre_', serialNumber1 = '1',
			serialNumber2 = '2', tag1 = 'tag_1', tag2 = 'tag_2';
		await AddToInventoryPage.inventoryModal.fillAssetCount(addAssetCount);
		await AddToInventoryPage.inventoryModal.productDetailForm.fillAssetNamePrefix(namePrefix);
		await FormFields.autocompleteSelectMultiple('location_id', 'ind', 0);
		await FormFields.autocompleteSelectMultiple('user_id', 'random', '0');
		await FormFields.autocompleteSelectMultiple('group_id', 'random', '0');
		await FormFields.selectSingle('customField.asset_state_1000723807', 1);
		await FormFields.selectSingle('customField.workspaceId', 0);
		await FormFields.autocompleteSelectMultiple('customField.lf_lookup_of_location_3', 'india', '0');

		await AddToInventoryPage.inventoryModal.moveToAssetDetailsForm();

		await AddToInventoryPage.inventoryModal.assetListForm.assetRows[0].cells[1].fillInputValue(serialNumber1);
		await AddToInventoryPage.inventoryModal.assetListForm.assetRows[0].cells[2].fillInputValue(tag1);
		await AddToInventoryPage.inventoryModal.assetListForm.assetRows[1].cells[1].fillInputValue(serialNumber2);
		await AddToInventoryPage.inventoryModal.assetListForm.assetRows[1].cells[2].fillInputValue(tag2);

		await AddToInventoryPage.inventoryModal.submitAssets();

		assert.ok(mockRequest.calledOnce, "Add asset api was called once");
		assert.deepEqual(
			mockRequest.lastArg.queryParams,
			{ type: INVENTORY_PRODUCTS[0].asset_type },
			"Request queryParams should match"
		);
		const selectedAssetState = INVENTORY_FIELDS.hardwares
			.find(({ field_header }) => field_header === 'Hardware').fields
			.find(({ name }) => name === 'asset_state_1000723807')
			.choices[1].value;
		const requesters = await this.fetch.request('search/autocomplete/requesters');
		const EXPECTED_REQUEST_BODY = {
			asset: {
				asset_type_id: INVENTORY_PRODUCTS[0].asset_type_id,
				location_id: locations[0].id,
				assets: [
					{
						name: `${namePrefix}_1`,
						serial_number: serialNumber1,
						asset_tag: tag1
					},
					{
						name: `${namePrefix}_2`,
						serial_number: serialNumber2,
						asset_tag: tag2
					}
				],
				group_id: `${GROUP_FIXTURES.groups[0].id}`,
				user_id: requesters.results[0].id,
				workspace_id: MOCK_DATA.workspaceIds[0],
				type_fields: {
					product_1000723807: INVENTORY_PRODUCTS[0].id,
					vendor_1000723807: this.purchaseOrder.vendorId,
					asset_state_1000723807: selectedAssetState,
					cost_1000723807: INVENTORY_PRODUCTS[0].cost,
					lf_lookup_of_location_3 : 11
				}
			}
		};
		const actualRequestBody = JSON.parse(mockRequest.lastArg.requestBody);
		delete actualRequestBody.asset.type_fields.acquisition_date_1000723807;
		assert.deepEqual(actualRequestBody, EXPECTED_REQUEST_BODY, "Request body should match");

		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.details.flash_success_message')),
			"Success flash was called once with proper message",
		);
	});

	test('Should submit inventory form for Consumables', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const locations = [{ id: 1000189554, name: 'India' }];
		this.server.get('/api/_/locations/search', ({ locations }));
		const mockRequest = this.sinon.fake(() => ({
			purchase_order: this.server.db.purchaseOrders[0],
			meta: { actions: [], next_eligible: [] },
		}));
		this.server.post('/api/_/purchase_orders/:id/add_assets', mockRequest);

		await renderComponent(this);

		await AddToInventoryPage.openInventoryModal();
		await AddToInventoryPage.inventoryModal.productCards[1].click();

		const addAssetCount = '1', namePrefix = 'pre_';
		await AddToInventoryPage.inventoryModal.fillAssetCount(addAssetCount);
		await AddToInventoryPage.inventoryModal.productDetailForm.fillAssetNamePrefix(namePrefix);
		await FormFields.autocompleteSelectMultiple('location_id', 'ind', 0);

		await AddToInventoryPage.inventoryModal.moveToAssetDetailsForm();

		assert.ok(mockRequest.calledOnce, "Add asset api was called once");
		assert.deepEqual(
			mockRequest.lastArg.queryParams,
			{ type: INVENTORY_PRODUCTS[1].asset_type },
			"Request queryParams should match"
		);
		const EXPECTED_REQUEST_BODY = {
			asset: {
				name: namePrefix,
				asset_type_id: INVENTORY_PRODUCTS[1].asset_type_id,
				location_id: locations[0].id,
				type_fields: {
					product_1000723809: INVENTORY_PRODUCTS[1].id,
					vendor_1000723809: this.purchaseOrder.vendorId,
					quantity_1000723809: parseInt(addAssetCount),
				}
			}
		};
		assert.deepEqual(mockRequest.lastArg.requestBody, JSON.stringify(EXPECTED_REQUEST_BODY), "Request body should match");

		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.details.flash_success_message')),
			"Success flash was called once with proper message",
		);
	});

	test('Should show validation error for consumables, on submission', async function (assert) {
		const errorFlash = spyFlashMessage('danger');

		await renderComponent(this);

		await AddToInventoryPage.openInventoryModal();
		await AddToInventoryPage.inventoryModal.productCards[1].click();

		await AddToInventoryPage.inventoryModal.productDetailForm.fillAssetNamePrefix('pre_');

		this.server.post('/api/_/purchase_orders/:id/add_assets', {}, 500);
		await AddToInventoryPage.inventoryModal.moveToAssetDetailsForm();
		assert.equal(
			errorFlash.getCall(0).firstArg,
			this.intl.t('fs.errors.something_went_wrong'),
			"Error flash was called once for 500 statusCode",
		);

		this.server.post('/api/_/purchase_orders/:id/add_assets', {
			errors: [{ field: 'duplicate-0-display_name', code: 'invalid_value' }],
		}, 400);
		await AddToInventoryPage.inventoryModal.moveToAssetDetailsForm();
		assert.equal(
			errorFlash.getCall(1).firstArg,
			this.intl.t('fs.applications.errors.duplicate_field', { name: 'display_name' }),
			"Error flash was called once with 400 error messages",
		);

		await AddToInventoryPage.closeInventoryModal();
	});

	test('Should submit consumables form with existing assets', async function (assert) {
		const successFlash = spyFlashMessage('success');
		const mockRequest = this.sinon.fake(() => ({
			purchase_order: this.server.db.purchaseOrders[0],
			meta: { actions: [], next_eligible: [] },
		}));
		this.server.patch('/api/_/purchase_orders/:id/update_asset', mockRequest);

		const asset = {
			id: 1000672902,
			name: 'Logitech display name',
			display_id: 123,
			type_fields: { quantity_1000723809: 2 },
		}
		this.server.get('/api/_/assets', () => ({ assets: [asset] }));

		await renderComponent(this);

		await AddToInventoryPage.openInventoryModal();
		await AddToInventoryPage.inventoryModal.productCards[1].click();

		await AddToInventoryPage.inventoryModal.productDetailForm.checkUpdateExiting();
		await AddToInventoryPage.inventoryModal.productDetailForm.updateExistingCards[0].click();

		await AddToInventoryPage.inventoryModal.submitAssets();

		assert.ok(mockRequest.calledOnce, "Update asset api was called once");
		const EXPECTED_REQUEST_BODY = {
			asset_id: asset.display_id,
			asset: {
				type_fields: {
					quantity_1000723809: asset.type_fields.quantity_1000723809 + 1,
				}
			}
		};
		assert.deepEqual(mockRequest.lastArg.requestBody, JSON.stringify(EXPECTED_REQUEST_BODY), "Request body should match");
		assert.ok(
			successFlash.calledOnceWithExactly(this.intl.t('fs.purchase_orders.details.ati_tab.flash_message.consumable_update')),
			"Success flash was called once with correct message",
		);
	});
})
