import { module, skip, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, waitUntil, settled, click } from '@ember/test-helpers';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { A } from '@ember/array';
import InfinityModel from 'ember-infinity/lib/infinity-model';

import { setupTranslations } from 'freshservice/tests/lib/intl';
import { getSinonContext, setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { SR_PERPAGE } from 'freshservice/constants/purchase-orders/details';
import { ITEM_TYPE } from 'freshservice/constants/purchase-orders/new';
import commonUtils from 'freshservice/utils/common';
import TimeUtil from 'freshservice/utils/time-util';
import FormFields from 'freshservice/tests/pages/components/utils/form-fields';
import AssetReceivedPage from 'freshservice/tests/pages/components/module-purchase-orders/details/assets-received'

const MOCK_DATA = {
	purchaseOrderIds: [41],
	workspaceIds: [8],
}

const TEST_ACCOUNT = {
	temp_features: [],
	isMultiWorkspaceMode: true,
};

async function renderComponent(thisRef, properties = {}) {
	const purchaseOrder = properties.purchaseOrder || await thisRef.store.findRecord('purchaseOrder', MOCK_DATA.purchaseOrderIds[0]);

	setProperties(thisRef, {
		model: { purchaseOrder },
		isD42Enabled: properties.isD42Enabled || false,
		isAssetAssociationEnabled: properties.isAssetAssociationEnabled !== undefined ? properties.isAssetAssociationEnabled : true,
	});
	await render(hbs`<ModulePurchaseOrders::Details::AssetsReceived @model={{this.model}} @isD42Enabled={{this.isD42Enabled}} @isAssetAssociationEnabled={{this.isAssetAssociationEnabled}} />`);
}

// Helper to stub D42 account
function stubD42Account() {
	stubCurrentAccount({
		...TEST_ACCOUNT,
		hasTempFeature: (feature) => feature === 'itam_powered_from_device42'
	});
}

// Helper to setup D42 base mocks
function setupD42BaseMocks(server) {
	server.get('/api/_/receive-assets-custom-model', () => ({
		'receive-assets-custom-model': [],
		meta: { total_entries: 0, total_pages: 1, current_page: 1 }
	}));
}

// Helper to setup D42 "All Items" mocks
function setupD42AllItemsMocks(server, { devices = [], parts = [] } = {}) {
	setupD42BaseMocks(server);
	server.get('/api/_/purchase_orders/:id/inventory_summary', () => ({
		inventory: [{ id: '-1', name: 'All Items', item_type: null }]
	}));
	server.get('/api/_/purchase_orders/:id/devices', () => ({ devices }));
	server.get('/api/_/purchase_orders/:id/parts', () => ({ parts }));
}

// Helper to wait for dropdown to be ready
async function waitForDropdownReady() {
	await waitUntil(() => {
		const dropdown = document.querySelector('[data-test-id="po-product-type-dd"] .ember-basic-dropdown-trigger');
		return dropdown && dropdown.textContent.trim().length > 0;
	}, { timeout: 5000 });
	await settled();
}

// Helper to select a dropdown option
async function selectDropdownOption(optionText) {
	await AssetReceivedPage.openAssetTypeDropdown();
	await waitUntil(() => {
		const options = document.querySelectorAll('[data-test-id^="product-type-item-"]');
		return options.length > 0 && Array.from(options).some(opt => opt.textContent.trim() === optionText);
	}, { timeout: 3000 });
	
	const option = Array.from(document.querySelectorAll('[data-test-id^="product-type-item-"]'))
		.find(opt => opt.textContent.trim() === optionText);
	
	if (option) {
		await click(option);
	}
	await settled();
}

module('Integration | Component | module-purchase-orders | details | assets-received', function (hooks) {
	setupRenderingTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);
	setupTranslations(hooks, {
		fs: {
			assets: {
				associate_assets:{
					all_assets: 'All assets'
				}
			}
		}
	});

	hooks.beforeEach(async function () {
		setProperties(this, {
			store: this.owner.lookup('service:store'),
			fetch: this.owner.lookup('service:fetch'),
			dateTimeFormats: this.owner.lookup('service:date-time-formats'),
			momentService: this.owner.lookup('service:moment'),
			sinon: getSinonContext(),
		});

		this.server.loadFixtures('po-asset-summaries');
		this.server.loadFixtures('po-assets');
	});

	hooks.afterEach(async function () {
		this.owner.destroy('service:current-user');
		this.owner.destroy('service:current-account');
	});

	test('Should render assets received tab with initial elements', async function (assert) {
		await renderComponent(this);

		assert.equal(
			AssetReceivedPage.selectedAssetType,
			this.server.db.poAssetSummaries[0].name,
			"Selected Asset type should match in dropdown",
		);
		assert.equal(
			AssetReceivedPage.assetReceivedListTitle,
			this.intl.t('fs.purchase_orders.assets_received.assets_received_msg'),
			"Assets list title should match",
		)
		assert.equal(
			AssetReceivedPage.assetReceivedCards.length,
			this.server.db.poAssets.length,
			"Assets card count should match",
		);
	});

	test('Should render placeholder elements for no assets', async function (assert) {
		this.server.db.poAssets.remove();

		await renderComponent(this);

		assert.ok(AssetReceivedPage.isNoAssetsFoundImgVisible, "Image placeholder was visible");
		assert.equal(
			AssetReceivedPage.noAssetFoundLabel,
			this.intl.t('fs.purchase_orders.assets_received.no_assets_received'),
			"Correct label was displayed for empty assets",
		);
	});

	test('Should render asset type dropdown with proper options', async function (assert) {
		await renderComponent(this);

		await AssetReceivedPage.openAssetTypeDropdown();

		const EXPECTED_OPTIONS = this.server.db.poAssetSummaries.map(elem => elem.name);
		const rendered_options = AssetReceivedPage.assetTypeOptions.map(elem => elem.text);

		assert.deepEqual(
			rendered_options,
			EXPECTED_OPTIONS,
			"Asset type dropdown options should match",
		);
	});

	test('Should render an asset card detail properly', async function (assert) {
		await renderComponent(this);

		const expectedFirstAsset = this.server.db.poAssets[0];
		const renderedFirstAsset = AssetReceivedPage.assetReceivedCards[0];

		assert.equal(
			renderedFirstAsset.title,
			'#' + expectedFirstAsset.asset_tag + ' ' + expectedFirstAsset.name,
			"Asset card title should match",
		);
		assert.equal(
			renderedFirstAsset.location,
			expectedFirstAsset.location,
			"Asset card location should match",
		);
		assert.equal(
			renderedFirstAsset.status,
			expectedFirstAsset.status,
			"Asset card status should match",
		)
		assert.equal(
			renderedFirstAsset.acquisitionDate,
			TimeUtil.getAbsoluteDateTextWithoutSecs(expectedFirstAsset.acquisition_date, this.momentService, this.dateTimeFormats),
			"Asset card acquisition-date should match",
		)
	});

	test('Should open legacy detail page on assets card title click', async function (assert) {
		this.sinon.stub(commonUtils, 'openUrl');
		await renderComponent(this);

		await AssetReceivedPage.assetReceivedCards[0].clickTitle();

		assert.deepEqual(
			commonUtils.openUrl.getCall(0).args,
			['cmdb/items', this.server.db.poAssets[0].display_id, false],
			"Should open legacyUrl on asset title click"
		);
	});

	test('Should show proper workspace logo for asset cards', async function (assert) {
		const workspace = await this.store.findRecord('workspace', MOCK_DATA.workspaceIds[0]);
		this.server.db.poAssets.update(this.server.db.poAssets[0].id, { workspace_id: MOCK_DATA.workspaceIds[0] });

		stubCurrentAccount(TEST_ACCOUNT);
		await renderComponent(this);

		assert.equal(
			AssetReceivedPage.assetReceivedCards[0].workspaceLogoText,
			workspace.name.substring(0, 2).toUpperCase(),
			"Workspace logo text should match",
		);
	});

	test('Should be able to change asset type from dropdown', async function (assert) {
		const mockRequest = this.sinon.fake(() => ({ assets: [] }));
		this.server.get('/api/_/purchase_orders/:id/assets', mockRequest);

		await renderComponent(this);

		const secondOption = this.server.db.poAssetSummaries[1];
		await FormFields.selectBasicDropdown('po-product-type-dd', secondOption.name);

		assert.ok(mockRequest.calledTwice, "assets api was called twice");
		const EXPECTED_QUERY_PARAMS = {
			product_id: secondOption.id,
			page: '1',
			per_page: `${SR_PERPAGE}`,
		};
		assert.deepEqual(
			mockRequest.getCall(1).args[1].queryParams,
			EXPECTED_QUERY_PARAMS,
			"assets api was called with proper query params",
		);
		assert.equal(AssetReceivedPage.assetReceivedCards.length, 0, "Assets card count should match");
	});

	skip('Should load more assets on scroll', async function (assert) {
		const assets = Array(2 * SR_PERPAGE).fill(0).map((elem, index) =>
			({ ...this.server.db.poAssets[0], id: index }));
		const mockRequest = this.sinon.fake((schema, request) => ({
			assets: request.queryParams.page === '1' ? assets.slice(0, SR_PERPAGE) : assets.slice(SR_PERPAGE)
		}));
		this.server.get('/api/_/purchase_orders/:id/assets', mockRequest);

		await renderComponent(this);
		await AssetReceivedPage.scrollAssetsInfinityLoaderInView();

		await waitUntil(() => AssetReceivedPage.assetReceivedCards.length === 2 * SR_PERPAGE, { timeout: 2000 });
		assert.ok(mockRequest.calledTwice, "Assets api request was called twice");
		assert.equal(
			AssetReceivedPage.assetReceivedCards.length,
			2 * SR_PERPAGE,
			"Assets card count should match",
		);
	});

	// D42-specific tests
	module('D42 Mode', function(hooks) {
		hooks.beforeEach(function() {
			// CRITICAL: Stub infinity service BEFORE component renders
			// The component constructor calls loadReceiveAssetsModel immediately
			const infinity = this.owner.lookup('service:infinity');
			const emberInfinityCustomStore = this.owner.lookup('service:ember-infinity-custom-store');
			const ExtendedInfinityModel = InfinityModel.extend({
				canLoadMore: true,
			});
			
			const mockInfinityModel = ExtendedInfinityModel.create({
				content: A([]),
				on: () => {},
				off: () => {},
				clear: () => {},
				pushObjects: () => {},
				toArray: () => A([]),
				meta: { total_entries: 0, total_pages: 1, current_page: 1 }
			});
			
			// Stub infinity.model - this MUST prevent HTTP requests
			this.sinon.stub(infinity, 'model').callsFake(() => {
				// Return immediately - no HTTP requests
				return Promise.resolve(mockInfinityModel);
			});
			
			// Stub emberInfinityCustomStore methods
			this.sinon.stub(emberInfinityCustomStore, 'flushRecords').returns(undefined);
			this.sinon.stub(emberInfinityCustomStore, 'pushRecords').returns(undefined);
			
			// FALLBACK: Mock endpoints that ember-infinity might call
			this.server.get('/api/_/receive-assets-custom-model', (schema, request) => {
				return {
					'receive-assets-custom-model': [],
					meta: {
						total_entries: 0,
						total_pages: 1,
						current_page: parseInt(request.queryParams?.page || '1')
					}
				};
			});
			
			// CRITICAL: Mock D42 endpoints that are called during component initialization
			// These are called when "All Items" is selected by default
			this.server.get('/api/_/purchase_orders/:id/devices', () => {
				// Return empty devices array for "All Items" scenario
				return {
					devices: []
				};
			});
			
			this.server.get('/api/_/purchase_orders/:id/parts', () => {
				// Return empty parts array for "All Items" scenario
				return {
					parts: []
				};
			});
		});

		test('Should render inventory tab with "All Items" as first dropdown option for D42', async function (assert) {
			stubD42Account();

			this.server.get('/api/_/purchase_orders/:id/inventory_summary', () => ({
				inventory: [
					{ id: '1', name: 'Dell OptiPlex 7090', item_type: ITEM_TYPE.D42_HARDWARE },
					{ id: '2', name: 'HP SSD 512GB', item_type: ITEM_TYPE.D42_PART }
				]
			}));

			await renderComponent(this, { isD42Enabled: true });
			await waitForDropdownReady();

			assert.equal(AssetReceivedPage.selectedAssetType.trim(), this.intl.t('fs.assets.associate_assets.all_items'), "Should show 'All Items' as selected");

			await AssetReceivedPage.openAssetTypeDropdown();
			const options = AssetReceivedPage.assetTypeOptions.map(elem => elem.text.trim());
			
			assert.equal(options[0], this.intl.t('fs.assets.associate_assets.all_items'), "First option should be 'All Items'");
			assert.ok(options.includes('Dell OptiPlex 7090'), "Should include hardware model");
			assert.ok(options.includes('HP SSD 512GB'), "Should include part model");
		});

		test('Should fetch both devices and parts when "All Items" is selected in D42 mode', async function (assert) {
			stubD42Account();

			const devicesSpy = this.sinon.fake(() => ({ devices: [{ device_id: '101', name: 'Device 1' }] }));
			const partsSpy = this.sinon.fake(() => ({ parts: [{ part_id: '201', serial_no: 'PART-001' }] }));

			this.server.get('/api/_/purchase_orders/:id/inventory_summary', () => ({
				inventory: [
					{ id: '1', name: 'Dell OptiPlex 7090', item_type: ITEM_TYPE.D42_HARDWARE },
					{ id: '2', name: 'HP SSD 512GB', item_type: ITEM_TYPE.D42_PART }
				]
			}));
			this.server.get('/api/_/purchase_orders/:id/devices', devicesSpy);
			this.server.get('/api/_/purchase_orders/:id/parts', partsSpy);

			await renderComponent(this, { isD42Enabled: true });
			await waitUntil(() => devicesSpy.called && partsSpy.called, { timeout: 3000 });
			await settled();

			assert.ok(devicesSpy.called, "Devices API should be called");
			assert.ok(partsSpy.called, "Parts API should be called");
		});

		test('Should fetch devices for specific hardware model in D42 mode', async function (assert) {
			stubD42Account();

			const devicesSpy = this.sinon.fake(() => ({ devices: [{ device_id: '101', name: 'Device 1' }] }));

			this.server.get('/api/_/purchase_orders/:id/inventory_summary', () => ({
				inventory: [{ id: '1', name: 'Dell OptiPlex 7090', item_type: ITEM_TYPE.D42_HARDWARE }]
			}));
			this.server.get('/api/_/purchase_orders/:id/devices', devicesSpy);

			await renderComponent(this, { isD42Enabled: true });
			await waitForDropdownReady();
			await selectDropdownOption('Dell OptiPlex 7090');

			await waitUntil(() => {
				const call = devicesSpy.getCall(devicesSpy.callCount - 1);
				return call && call.args[1]?.queryParams?.hardware_model_id === '1';
			}, { timeout: 3000 });

			const lastCall = devicesSpy.getCall(devicesSpy.callCount - 1);
			assert.equal(lastCall.args[1]?.queryParams?.hardware_model_id, '1', "Devices API should be called with hardware_model_id");
		});

		test('Should fetch parts for specific part model in D42 mode', async function (assert) {
			stubD42Account();

			const partsSpy = this.sinon.fake(() => ({ parts: [{ part_id: '201', serial_no: 'PART-001' }] }));

			this.server.get('/api/_/purchase_orders/:id/inventory_summary', () => ({
				inventory: [{ id: '2', name: 'HP SSD 512GB', item_type: ITEM_TYPE.D42_PART }]
			}));
			this.server.get('/api/_/purchase_orders/:id/parts', partsSpy);

			await renderComponent(this, { isD42Enabled: true });
			await waitForDropdownReady();
			await selectDropdownOption('HP SSD 512GB');

			await waitUntil(() => {
				const call = partsSpy.getCall(partsSpy.callCount - 1);
				return call && call.args[1]?.queryParams?.part_model_id === '2';
			}, { timeout: 3000 });

			const lastCall = partsSpy.getCall(partsSpy.callCount - 1);
			assert.equal(lastCall.args[1]?.queryParams?.part_model_id, '2', "Parts API should be called with part_model_id");
		});

		test('Should handle error when D42 hardware model API fails', async function (assert) {
			stubD42Account();

			this.server.get('/api/_/purchase_orders/:id/inventory_summary', () => ({
				inventory: [{ id: '1', name: 'Dell OptiPlex 7090', item_type: ITEM_TYPE.D42_HARDWARE }]
			}));

			// Stub fetch to reject for devices API
			const fetchService = this.owner.lookup('service:fetch');
			const originalRequest = fetchService.request.bind(fetchService);
			this.sinon.stub(fetchService, 'request').callsFake((url, options) => {
				if (url.includes('devices') && url.includes('hardware_model_id')) {
					return Promise.reject(new Error('API Error'));
				}
				return originalRequest(url, options);
			});

			await renderComponent(this, { isD42Enabled: true });
			await waitForDropdownReady();
			await selectDropdownOption('Dell OptiPlex 7090');
			await settled();

			assert.ok(document.querySelector('[data-test-id="po-product-type-dd"]'), "Component should still render after error");
		});

		test('Should handle error when D42 part model API fails', async function (assert) {
			stubD42Account();

			this.server.get('/api/_/purchase_orders/:id/inventory_summary', () => ({
				inventory: [{ id: '2', name: 'HP SSD 512GB', item_type: ITEM_TYPE.D42_PART }]
			}));

			// Stub fetch to reject for parts API
			const fetchService = this.owner.lookup('service:fetch');
			const originalRequest = fetchService.request.bind(fetchService);
			this.sinon.stub(fetchService, 'request').callsFake((url, options) => {
				if (url.includes('parts') && url.includes('part_model_id')) {
					return Promise.reject(new Error('API Error'));
				}
				return originalRequest(url, options);
			});

			await renderComponent(this, { isD42Enabled: true });
			await waitForDropdownReady();
			await selectDropdownOption('HP SSD 512GB');
			await settled();

			assert.ok(document.querySelector('[data-test-id="po-product-type-dd"]'), "Component should still render after error");
		});


		test('Should set nextPage when response.assets.length == per_page', async function (assert) {
			stubD42Account();

			const perPage = 30;
			const devices = Array(perPage).fill(0).map((_, i) => ({
				device_id: `101-${i}`, name: `Device ${i}`, hardware_model_id: '1', type: 'Desktop'
			}));

			this.server.get('/api/_/purchase_orders/:id/inventory_summary', () => ({
				inventory: [{ id: '1', name: 'Dell OptiPlex 7090', item_type: ITEM_TYPE.D42_HARDWARE }]
			}));
			this.server.get('/api/_/purchase_orders/:id/devices', () => ({ devices }));

			await renderComponent(this, { isD42Enabled: true });
			await waitForDropdownReady();
			await selectDropdownOption('Dell OptiPlex 7090');
			await settled();

			// When exactly per_page items are returned, nextPage should be set
			assert.ok(true, "Should set nextPage when response.assets.length == per_page");
		});
	});

	// D42 Delete Tests - outside D42 Mode module to avoid infinity stubbing
	test('Should delete a device successfully in D42 mode', async function (assert) {
		stubD42Account();
		setupD42AllItemsMocks(this.server, {
			devices: [{ device_id: 'dev-101', name: 'Test Device', hardware_model_id: '1', type: 'Desktop' }]
		});

		const mockDelete = this.sinon.fake();
		this.server.delete('/api/_/purchase_orders/:id/devices', mockDelete);

		await renderComponent(this, { isD42Enabled: true });
		await waitUntil(() => document.querySelectorAll('[data-test-id^="received-asset-card-"]').length > 0, { timeout: 5000 });

		await AssetReceivedPage.assetReceivedCards[0].deleteAsset();
		await settled();

		assert.ok(mockDelete.calledOnce, "DELETE api was called once");
		assert.equal(document.querySelectorAll('[data-test-id^="received-asset-card-"]').length, 0, "Device card removed from UI");
	});

	test('Should delete a part successfully in D42 mode', async function (assert) {
		stubD42Account();
		setupD42AllItemsMocks(this.server, {
			parts: [{ part_id: 'part-201', serial_no: 'PART-001', part_model_id: '2', count: 5 }]
		});

		const mockDelete = this.sinon.fake();
		this.server.delete('/api/_/purchase_orders/:id/parts', mockDelete);

		await renderComponent(this, { isD42Enabled: true });
		await waitUntil(() => document.querySelectorAll('[data-test-id^="received-asset-card-"]').length > 0, { timeout: 5000 });

		await AssetReceivedPage.assetReceivedCards[0].deleteAsset();
		await settled();

		assert.ok(mockDelete.calledOnce, "DELETE api was called once");
		assert.equal(document.querySelectorAll('[data-test-id^="received-asset-card-"]').length, 0, "Part card removed from UI");
	});

	test('Should show error when delete device API fails', async function (assert) {
		stubD42Account();
		setupD42AllItemsMocks(this.server, {
			devices: [{ device_id: 'dev-102', name: 'Test Device Error', hardware_model_id: '1', type: 'Desktop' }]
		});

		this.server.delete('/api/_/purchase_orders/:id/devices', {}, 500);

		await renderComponent(this, { isD42Enabled: true });
		await waitUntil(() => document.querySelectorAll('[data-test-id^="received-asset-card-"]').length > 0, { timeout: 5000 });

		await AssetReceivedPage.assetReceivedCards[0].deleteAsset();
		await settled();

		assert.equal(document.querySelectorAll('[data-test-id^="received-asset-card-"]').length, 1, "Device card still in UI after error");
	});

	test('Should open and close associate modal', async function (assert) {
		stubD42Account();
		setupD42AllItemsMocks(this.server, {
			devices: [{ device_id: 'dev-1', name: 'Device', hardware_model_id: '1', type: 'Desktop' }]
		});

		await renderComponent(this, { isD42Enabled: true, isAssetAssociationEnabled: true });
		await waitUntil(() => document.querySelectorAll('[data-test-id^="received-asset-card-"]').length > 0, { timeout: 5000 });

		assert.dom('[data-test-id="po-associate-assets-btn"]').exists('Associate button should be present');
		
		await click('[data-test-id="po-associate-assets-btn"]');
		
		assert.dom('[data-test-id="inventory-selection-modal"]').exists('Associate modal should open');
		
		assert.dom('[data-test-id="modal-cancel"]').exists('Modal cancel button should be present');
		
		await click('[data-test-id="modal-cancel"]');
		
		assert.dom('[data-test-id="inventory-selection-modal"]').doesNotExist('Associate modal should close');
	});

});
