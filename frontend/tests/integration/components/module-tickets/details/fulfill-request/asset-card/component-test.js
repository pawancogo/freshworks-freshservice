import { module, test } from 'qunit';
import { hbs } from 'ember-cli-htmlbars';
import { render, click } from '@ember/test-helpers';
import { triggerEvent } from '@ember/test-helpers';

// setups
import { setupRenderingTest } from 'ember-qunit';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';

const TEST_ACCOUNT = {
	id: 1,
};

async function renderAssetCard(context, options = {}) {
	const {
		asset = context.mockAsset,
		showRemoveBtn = false,
		isItemConsumable = false,
		deleteAsset = context.deleteAsset,
		consumableReqItemQtyDetails = context.consumableQtyDetails,
		updateConsumableQty = context.updateConsumableQty
	} = options;

	// Set properties on context for template binding
	context.setProperties({
		asset,
		showRemoveBtn,
		isItemConsumable,
		deleteAsset,
		consumableReqItemQtyDetails,
		updateConsumableQty
	});

	// Render with all props - component will handle which ones to use
	await render(hbs`<ModuleTickets::Details::FulfillRequest::AssetCard 
		@asset={{this.asset}}
		@showRemoveBtn={{this.showRemoveBtn}}
		@isItemConsumable={{this.isItemConsumable}}
		@deleteAsset={{this.deleteAsset}}
		@consumableReqItemQtyDetails={{this.consumableReqItemQtyDetails}}
		@updateConsumableQty={{this.updateConsumableQty}}
	/>`);
}

module('Integration | Component | module-tickets/details/fulfill-request/asset-card', function (hooks) {
	setupRenderingTest(hooks);
	setupTranslations(hooks);

	hooks.beforeEach(function () {
		// Stub current account for all tests
		stubCurrentAccount(TEST_ACCOUNT);

		// Mock asset data
		this.mockAsset = {
			id: 123,
			name: 'Test Laptop',
			department: {
				name: 'Engineering'
			},
			location: {
				name: 'New York Office'
			},
			asset_tag: 'ASSET-001',
			quantity: 10
		};

		// Mock functions
		this.deleteAsset = () => {};
		this.updateConsumableQty = () => {};

		// Mock consumable quantity details
		this.consumableQtyDetails = {
			123: 5
		};
	});

	test('it renders asset card with basic information', async function (assert) {
		await renderAssetCard(this);

		// Assert card is rendered
		assert.dom('[data-test-id="asset-card"]').exists('Asset card is rendered');
		
		// Assert asset name
		assert.dom('.asset-title').hasText('Test Laptop', 'Asset name is displayed');
		
		// Assert department
		assert.dom('[data-test-id="department-value"]').hasText('Engineering', 'Department name is displayed');
		
		// Assert location
		assert.dom('[data-test-id="location-value"]').hasText('New York Office', 'Location name is displayed');
		
		// Assert asset tag
		assert.dom('[data-test-id="asset-tag-value"]').hasText('ASSET-001', 'Asset tag is displayed');
		
		// Assert asset icon is present
		assert.dom('.asset-icon-box .asset-icon').exists('Asset icon is displayed');
		
		// Assert all labels and sections are present
		assert.dom('.asset-secondary-title .with-dot-separator').exists('Department section is displayed');
		assert.dom('.asset-secondary-title .location-text').exists('Location section is displayed');
		assert.dom('.asset-secondary-title .asset-tag-text').exists('Asset tag section is displayed');
	});

	test('it renders remove button conditionally based on showRemoveBtn prop', async function (assert) {
		// Test when showRemoveBtn is false
		await renderAssetCard(this);
		assert.dom('.asset-delete-icon').doesNotExist('Remove button is not displayed when showRemoveBtn is false');

		// Test when showRemoveBtn is true
		await renderAssetCard(this, { showRemoveBtn: true });
		assert.dom('.asset-delete-icon').exists('Remove button is displayed when showRemoveBtn is true');
		assert.dom('.asset-delete-icon').hasAttribute('type', 'button', 'Remove button has correct type');
		assert.dom('.asset-delete-icon svg').exists('Remove button has SVG icon');
	});

	test('it calls deleteAsset action when remove button is clicked', async function (assert) {
		assert.expect(1);

		this.deleteAsset = (asset) => {
			assert.strictEqual(asset, this.mockAsset, 'deleteAsset called with correct asset');
		};

		await renderAssetCard(this, { showRemoveBtn: true });

		await click('.asset-delete-icon');
	});

	test('it renders consumable card with quantity input', async function (assert) {
		await renderAssetCard(this, { isItemConsumable: true });

		// Assert consumable class is added
		assert.dom('.fulfill-asset-card').hasClass('consumable-item', 'Consumable class is added');
		
		// Assert quantity input field is displayed
		assert.dom('.qty-input-field').exists('Quantity input field is displayed');
		assert.dom('.qty-input-field input[type="number"]').exists('Quantity input is rendered');
		assert.dom('.qty-input-field input[type="number"]').hasValue('5', 'Current quantity is displayed');
		
		// Assert max quantity is displayed
		assert.dom('.qty-text').hasText('/ 10', 'Maximum quantity is displayed');
		
		// Assert quantity label is present
		assert.dom('.qty-input-field span').exists('Quantity label is displayed');
	});

	test('it disables quantity input when asset is not in consumableReqItemQtyDetails', async function (assert) {
		this.emptyQtyDetails = {};

		await renderAssetCard(this, { 
			isItemConsumable: true, 
			consumableReqItemQtyDetails: this.emptyQtyDetails 
		});

		// Assert quantity input is disabled
		assert.dom('.qty-input-field input[type="number"]').isDisabled('Quantity input is disabled');
		assert.dom('.qty-input-field input[type="number"]').hasValue('', 'Quantity input is empty when disabled');
	});

	test('it calls updateConsumableQty action when quantity is changed', async function (assert) {
		assert.expect(1);

		this.updateConsumableQty = (asset) => {
			assert.strictEqual(asset, this.mockAsset, 'updateConsumableQty called with correct asset');
		};

		await renderAssetCard(this, { isItemConsumable: true });

		await triggerEvent('.qty-input-field input[type="number"]', 'change');
	});

	test('it generates correct asset URL and link attributes', async function (assert) {
		// Test legacy URL format
		await renderAssetCard(this);
		assert.dom('.asset-item a').hasAttribute('href', '/cmdb/items/123', 'Legacy asset URL is correct');
		assert.dom('.asset-item a').hasAttribute('target', '_blank', 'Link opens in new tab');
		assert.dom('.asset-item a').hasAttribute('rel', 'noopener noreferrer', 'Link has security attributes');
		assert.dom('.asset-item a svg.ember-svg').exists('Open new tab icon is displayed');

		// Test Device42 URL format
		stubCurrentAccount({
			...TEST_ACCOUNT,
			isD42Enabled: true,
		});

		await renderAssetCard(this);
		assert.dom('.asset-item a').hasAttribute('href', '/itam/core/device/123', 'Device42 asset URL is correct');
		assert.dom('.asset-item a').hasAttribute('target', '_blank', 'Link opens in new tab');
		assert.dom('.asset-item a').hasAttribute('rel', 'noopener noreferrer', 'Link has security attributes');
	});

	test('it displays default dashes when optional fields are missing', async function (assert) {
		this.assetWithoutOptionalFields = {
			id: 456,
			name: 'Test Asset',
			department: {},
			location: {},
			asset_tag: null
		};

		await renderAssetCard(this, { asset: this.assetWithoutOptionalFields });

		// Assert default dashes are displayed
		assert.dom('[data-test-id="department-value"]').hasText('--', 'Department shows default dash');
		assert.dom('[data-test-id="location-value"]').hasText('--', 'Location shows default dash');
		assert.dom('[data-test-id="asset-tag-value"]').hasText('--', 'Asset tag shows default dash');
	});

});
