import { module, test } from 'qunit';
import { render } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | module-itam | d42-asset-replacement-modal | d42-table', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	let sinon;

	hooks.beforeEach(function() {
		sinon = getSinonContext();

		// Add required translations for testing
		this.intl.addTranslations('en', {
			'fs.common.select': 'Select',
			'fs.common.name': 'Name',
			'fs.common.location': 'Location',
			'fs.common.device': 'Device',
			'fs.form.attachfile.total': 'Total',
			'fs.d42.associate_ci.category_dropdown.devices': 'Devices'
		});

		// Create mock assets matching Device42 API format
		this.assets = [
			{
				deviceId: 51,
				name: 'Laptop Dell XPS 15',
				assetTag: 'LT-001',
				locationId: 2155,
				locationName: 'San Francisco Office'
			},
			{
				deviceId: 124,
				name: 'Laptop MacBook Pro',
				assetTag: 'LT-002',
				locationId: 5102,
				locationName: 'New York Office'
			},
			{
				deviceId: 216,
				name: 'Laptop ThinkPad X1',
				assetTag: 'LT-003',
				locationId: 2155,
				locationName: 'San Francisco Office'
			}
		];

		this.setProperties({
			assetList: this.assets,
			totalCount: 3,
			page: 1,
			perPage: 30,
			isLoading: false,
			selectedAsset: null,
			onAssetSelect: sinon.spy(),
			onPageChange: sinon.spy()
		});
	});

	test('it renders the D42 table with correct structure', async function(assert) {
		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		assert.dom('.d42-assets-table').exists('Table is rendered');
		assert.dom('.d42-assets-table thead').exists('Table header exists');
		assert.dom('.d42-assets-table tbody').exists('Table body exists');
		assert.dom('.d42-assets-footer').exists('Table footer exists');
	});

	test('it displays correct table headers', async function(assert) {
		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		const headerCells = this.element.querySelectorAll('.d42-table-header-cell');
		assert.equal(headerCells.length, 3, 'Should have 3 header cells (checkbox + name + location)');
		
		// First column is checkbox (empty header with aria-label)
		assert.dom(headerCells[0]).hasAttribute('aria-label', 'Select', 'First header has Select aria-label');
		
		// Second column is Name
		assert.dom(headerCells[1]).hasText('Name', 'Second header is Name');
		
		// Third column is Location
		assert.dom(headerCells[2]).hasText('Location', 'Third header is Location');
	});

	test('it displays all assets in the table', async function(assert) {
		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		const rows = this.element.querySelectorAll('.d42-table-row');
		assert.equal(rows.length, 3, 'Should display 3 asset rows');

		// Check first row
		assert.dom(rows[0].querySelector('.d42-name-cell')).hasText('Laptop Dell XPS 15', 'First asset name is correct');
		assert.dom(rows[0].querySelector('.d42-location-cell')).hasText('San Francisco Office', 'First asset location is correct');

		// Check second row
		assert.dom(rows[1].querySelector('.d42-name-cell')).hasText('Laptop MacBook Pro', 'Second asset name is correct');
		assert.dom(rows[1].querySelector('.d42-location-cell')).hasText('New York Office', 'Second asset location is correct');
	});

	test('it displays radio buttons for each asset', async function(assert) {
		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		const radioButtons = this.element.querySelectorAll('.d42-asset-radio');
		assert.equal(radioButtons.length, 3, 'Should have 3 radio buttons');

		radioButtons.forEach((radio, index) => {
			assert.dom(radio).hasAttribute('type', 'radio', `Radio button ${index + 1} has correct type`);
			assert.dom(radio).hasAttribute('name', 'd42-asset-radio', `Radio button ${index + 1} has correct name`);
		});
	});

	test('it calls onAssetSelect when a radio button is clicked', async function(assert) {
		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		const firstRadio = this.element.querySelector('.d42-asset-radio');
		await firstRadio.click();

		assert.ok(this.onAssetSelect.calledOnce, 'onAssetSelect was called once');
		assert.deepEqual(this.onAssetSelect.firstCall.args[0], this.assets[0], 'onAssetSelect was called with correct asset');
	});

	test('it highlights the selected row', async function(assert) {
		this.set('selectedAsset', this.assets[1]);

		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		const rows = this.element.querySelectorAll('.d42-table-row');
		assert.dom(rows[0]).doesNotHaveClass('d42-selected-row', 'First row is not selected');
		assert.dom(rows[1]).hasClass('d42-selected-row', 'Second row is selected');
		assert.dom(rows[2]).doesNotHaveClass('d42-selected-row', 'Third row is not selected');
	});

	test('it displays loading shimmer when isLoading is true', async function(assert) {
		this.set('isLoading', true);

		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		assert.dom('.d42-assets-table-loading-wrapper').exists('Loading wrapper is visible');
		assert.dom('.d42-assets-table').doesNotExist('Table is hidden during loading');
	});

	test('it displays loading shimmer when totalCount is null', async function(assert) {
		this.set('totalCount', null);

		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		assert.dom('.d42-assets-table-loading-wrapper').exists('Loading wrapper is visible when count is null');
		assert.dom('.d42-assets-table').doesNotExist('Table is hidden when count is null');
	});

	test('it displays empty state when asset list is empty', async function(assert) {
		this.set('assetList', []);

		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{0}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		assert.dom('.d42-empty-state').exists('Empty state is displayed');
		assert.dom('.d42-assets-table').doesNotExist('Table is not displayed when empty');
	});

	test('it displays pagination component', async function(assert) {
		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		assert.dom('.d42-pagination-wrapper').exists('Pagination wrapper exists');
	});

	test('it displays correct total count with singular device name', async function(assert) {
		this.set('totalCount', 1);
		this.set('assetList', [this.assets[0]]);

		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		// Check that total count displays the count and device type name
		assert.dom('.d42-total-count').includesText('Total 1 Device', 'Shows total count with singular device type');
	});

	test('it displays correct total count with plural device name', async function(assert) {
		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		// Check that total count displays the count and device type name
		assert.dom('.d42-total-count').includesText('Total 3 Devices', 'Shows total count with plural device type');
		assert.dom('.d42-count-number').hasText('3', 'Count number is styled correctly');
	});

	test('it handles missing location gracefully', async function(assert) {
		const assetsWithoutLocation = [
			{
				deviceId: 26077,
				name: 'Laptop Dell XPS 15',
				assetTag: 'LT-001',
				locationId: null,
				locationName: null
			}
		];
		this.set('assetList', assetsWithoutLocation);

		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{1}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		assert.dom('.d42-location-cell').hasText('--', 'Shows default double dash for missing location');
	});

	test('radio buttons have proper accessibility attributes', async function(assert) {		
		assert.expect(this.assets.length * 3);
		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		const radioButtons = this.element.querySelectorAll('.d42-asset-radio');
		
		radioButtons.forEach((radio, index) => {
			const assetId = this.assets[index].deviceId;
			assert.dom(radio).hasAttribute('id', `d42-asset-radio-${assetId}`, 'Radio has correct id');
			
			// Check that a label with matching 'for' attribute exists
			const label = this.element.querySelector(`label[for="d42-asset-radio-${assetId}"]`);
			assert.ok(label, 'Label with matching for attribute exists');
			assert.dom(label).hasClass('d42-asset-label', 'Label has correct class');
		});
	});

	test('asset name cells contain label elements', async function(assert) {
		assert.expect(this.assets.length * 2);

		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		const nameCells = this.element.querySelectorAll('.d42-name-cell');
		
		nameCells.forEach((cell, index) => {
			const assetId = this.assets[index].deviceId;
			const label = cell.querySelector('label.d42-asset-label');
			assert.ok(label, 'Name cell contains a label element');
			assert.dom(label).hasAttribute('for', `d42-asset-radio-${assetId}`, 'Label has correct for attribute');
		});
	});

	test('it applies correct test-id attribute to rows', async function(assert) {
		await render(hbs`
			<ModuleItam::D42AssetReplacementModal::D42Table
				@assetList={{this.assetList}}
				@totalCount={{this.totalCount}}
				@page={{this.page}}
				@perPage={{this.perPage}}
				@isLoading={{this.isLoading}}
				@selectedAsset={{this.selectedAsset}}
				@onAssetSelect={{this.onAssetSelect}}
				@onPageChange={{this.onPageChange}}
			/>
		`);

		assert.dom('[data-test-id="d42-asset-row"]').exists({ count: 3 }, 'All rows have test-id attribute');
	});
});
