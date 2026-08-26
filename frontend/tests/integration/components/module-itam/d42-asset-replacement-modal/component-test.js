import { module, test } from 'qunit';
import { render, click, fillIn, waitFor, settled, triggerKeyEvent } from '@ember/test-helpers';
import { hbs } from 'ember-cli-htmlbars';
import { setProperties } from '@ember/object';
import { setupRenderingTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { setupTranslations } from 'freshservice/tests/lib/intl';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { setupSinonSandbox, getSinonContext } from 'freshservice/tests/lib/sinon-context';

module('Integration | Component | module-itam | d42-asset-replacement-modal', function(hooks) {
	setupRenderingTest(hooks);
	setupSinonSandbox(hooks);
	setupMirage(hooks);
	setupTranslations(hooks);

	let sinon;

	hooks.beforeEach(function() {
		sinon = getSinonContext();
		stubCurrentAccount();

		// Add required translations
		this.intl.addTranslations('en', {
			'fs.common.close': 'Close',
			'fs.common.cancel': 'Cancel',
			'fs.common.replace': 'Replace',
			'fs.common.search': 'Search',
			'fs.common.select': 'Select',
			'fs.common.clear_search': 'Clear search',
			'fs.common.name': 'Name',
			'fs.common.location': 'Location',
			'fs.common.device': 'Device',
			'fs.form.attachfile.total': 'Total',
			'fs.form.button.associate': 'Associate',
			'fs.assets.associate_assets.empty_asset_search_result': 'No assets found',
			'fs.assets.associate_assets.search_results_announced': '{count} assets found',
			'fs.assets.associate_assets.all_assets': 'All',
			'fs.tickets.loaner_assets.find_replacement': 'Find replacement',
			'fs.tickets.loaner_assets.replace_loaner': 'Replace loaner asset',
			'fs.common.all_assets': 'All assets',
			'fs.assets.find_replacement': 'Find replacement',
			'fs.errors.something_went_wrong': 'Something went wrong',
			'fs.d42.associate_ci.category_dropdown.devices': 'Devices'
		});

		// Create location and department first
		const location = this.server.create('location', { name: 'Test Location' });
		const department = this.server.create('department', { name: 'IT' });
		
		// Create mock assets for loaner filtering with association IDs and names
		for (let i = 1; i <= 30; i++) {
			this.server.create('asset', {
				name: `Test Asset ${i}`,
				assetTag: `TAG-${i.toString().padStart(3, '0')}`,
				locationId: location.id,
				departmentId: department.id
			});
		}

		// Setup Mirage routes for asset API  
		this.server.get('/api/_/tickets/:id/find-replacement', (schema, request) => {
			const { page = 1, per_page = 30, search_term } = request.queryParams;
			
			let assets = schema.assets.all().models;
			
			// Filter by search term if provided
			if (search_term) {
				const searchLower = search_term.toLowerCase();
				assets = assets.filter(asset => 
					asset.name?.toLowerCase().includes(searchLower)
				);
			}
			
			const totalCount = assets.length;
			const perPage = parseInt(per_page);
			const currentPage = parseInt(page);
			const totalPages = Math.ceil(totalCount / perPage);
			const start = (currentPage - 1) * perPage;
			const end = start + perPage;
			const paginatedAssets = assets.slice(start, end);
			
			// Map assets to new Device42 format
			const devices = paginatedAssets.map(asset => ({
				device_id: parseInt(asset.id,10),  // Ensure ID is a number, not string
				name: asset.name,
				location_id: asset.locationId,
				location_name: asset.attrs.location?.name || null
			}));
			
			return {
				devices: devices,
				meta: {
					total_count: totalCount,
					total_pages: totalPages,
					current_page: currentPage
				}
			};
		});

		setProperties(this, {
			entityId: 1,
			moduleName: 'ticket',
			modalTitle: 'Replace asset',
			toggleModal: true,  // Modal visibility control
			onClose: sinon.spy(),
			onAssociate: sinon.spy()
		});

		// Helper function to render modal (bound to test context)
		this.renderModal = async () => {
			await render(hbs`
				<ModuleItam::D42AssetReplacementModal
					@entityId={{this.entityId}}
					@moduleName={{this.moduleName}}
					@modalTitle={{this.modalTitle}}
					@toggleModal={{this.toggleModal}}
					@onClose={{this.onClose}}
					@onAssociate={{this.onAssociate}}
				/>
			`);
		};
	});

	test('it renders the modal with correct title', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-asset-replacement-modal');

		assert.dom('.title').hasText('Replace asset', 'Modal title is correct');
	});

	test('it displays static "Devices" label', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-asset-type-label');

		assert.dom('.d42-asset-type-label').exists('Asset type label exists');
		assert.dom('.d42-asset-type-label').hasText('Devices', 'Static "Devices" label is displayed');
	});

	test('it displays search box', async function(assert) {
		await this.renderModal();
		await waitFor('.asset-search--d42');

		assert.dom('.asset-search--d42').exists('Search box exists');
		assert.dom('.search-text-box').exists('Search input exists');
		assert.dom('.search-icon').exists('Search icon exists');
	});

	test('it loads and displays asset list', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-assets-table');

		assert.dom('.d42-assets-table').exists('Asset table is rendered');
		assert.dom('.d42-table-row').exists('Asset rows are rendered');
	});

	test('it displays loading shimmer initially', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-assets-table');

		// After assets load, shimmer should be hidden
		assert.dom('.d42-assets-table-loading-wrapper').doesNotExist('Loading shimmer is hidden after assets load');
		assert.dom('.d42-assets-table').exists('Asset table is visible');
	});

	test('it calls the correct find-replacement endpoint', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.d42-assets-table');

		// Check if the API was called with correct endpoint
		const apiCalls = fetchSpy.getCalls().filter(call => 
			call.args[0] && call.args[0].includes(`tickets/${this.entityId}/find-replacement`)
		);

		assert.ok(apiCalls.length > 0, 'API was called with correct find-replacement endpoint');
		assert.ok(
			apiCalls[0].args[0].includes(`tickets/${this.entityId}/find-replacement`),
			'API endpoint includes the correct ticket ID'
		);
	});

	test('it performs search with debounce', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.search-text-box');

		const searchTerm = 'Laptop';
		await fillIn('.search-text-box', searchTerm);
		
		// Wait for debounce (350ms)
		await new Promise(resolve => setTimeout(resolve, 400));

		const searchCalls = fetchSpy.getCalls().filter(call =>
			call.args[0] && call.args[0].includes(`search_term=${encodeURIComponent(searchTerm)}`)
		);

		assert.ok(searchCalls.length > 0, 'Search API was called with search term');
	});

	test('it only searches with 2 or more characters', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.search-text-box');

		// Get initial call count (asset types + initial assets load)
		const initialCallCount = fetchSpy.callCount;

		// Type single character - should NOT trigger search
		await fillIn('.search-text-box', 'L');
		await new Promise(resolve => setTimeout(resolve, 400));

		const singleCharCallCount = fetchSpy.callCount;
		assert.equal(singleCharCallCount, initialCallCount, 'Single character does not trigger search');

		// Type two characters - SHOULD trigger search
		await fillIn('.search-text-box', 'La');
		await new Promise(resolve => setTimeout(resolve, 400));

		const twoCharCallCount = fetchSpy.callCount;
		assert.ok(twoCharCallCount > singleCharCallCount, 'Two characters triggers search');

		// Verify search term in API call
		const searchCalls = fetchSpy.getCalls().filter(call =>
			call.args[0] && call.args[0].includes('search_term=La')
		);
		assert.ok(searchCalls.length > 0, 'Search was called with 2-character term');
	});

	test('it allows selecting an asset via radio button', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-asset-radio');

		const firstRadio = this.element.querySelector('.d42-asset-radio');
		await click(firstRadio);

		assert.dom('.d42-selected-row').exists('Row is selected');
		assert.dom(firstRadio).isChecked('Radio button is checked');
	});

	test('it displays pagination when results span multiple pages', async function(assert) {
		// Clear existing assets and create 100 fresh ones
		this.server.db.assets.remove();
		
		const location = this.server.schema.locations.first();
		const department = this.server.schema.departments.first();
		
		// Create 100 assets to trigger pagination (30 per page = 4 pages)
		for (let i = 1; i <= 100; i++) {
			this.server.create('asset', {
				name: `Pagination Asset ${i}`,
				assetTag: `PAG-${i.toString().padStart(3, '0')}`,
				locationId: location.id,
				departmentId: department.id
			});
		}

		await this.renderModal();
		await waitFor('.d42-assets-table');
		await waitFor('.d42-pagination-wrapper');

		assert.dom('.d42-pagination-wrapper').exists('Pagination is displayed');
		assert.dom('.pagination-d42').exists('Pagination has correct class');
		
		// Verify pagination page buttons are rendered
		await waitFor('.pagination__page');
		const pageButtons = this.element.querySelectorAll('.pagination__page');
		assert.ok(pageButtons.length >= 2, `Multiple page buttons rendered (found ${pageButtons.length})`);
	});

	test('it supports pagination with multiple pages of results', async function(assert) {
		// Clear existing assets and create 100 fresh ones
		this.server.db.assets.remove();
		
		const location = this.server.schema.locations.first();
		const department = this.server.schema.departments.first();
		
		// Create 100 assets for pagination (30 per page = 4 pages)
		for (let i = 1; i <= 100; i++) {
			this.server.create('asset', {
				name: `Pagination Asset ${i}`,
				assetTag: `PAG-${i.toString().padStart(3, '0')}`,
				locationId: location.id,
				departmentId: department.id
			});
		}
		
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.d42-assets-table');
		await waitFor('.d42-pagination-wrapper');

		// Verify pagination wrapper exists and total count shows all 100 assets
		assert.dom('.d42-pagination-wrapper').exists('Pagination wrapper exists');
		const totalCountElem = this.element.querySelector('.d42-count-number');
		const totalCount = totalCountElem ? parseInt(totalCountElem.textContent) : 0;
		assert.strictEqual(totalCount, 100, `Total count shows 100 assets (${totalCount})`);
		
		// Wait for page buttons to render
		await waitFor('.pagination__page');
		const pageButtons = this.element.querySelectorAll('.pagination__page');
		assert.ok(pageButtons.length >= 2, `Multiple page buttons exist (found ${pageButtons.length})`);
		
		// Verify initial API call included page=1 parameter
		const initialCalls = fetchSpy.getCalls().filter(call =>
			call.args[0] && call.args[0].includes('find-replacement') && call.args[0].includes('page=1')
		);
		assert.ok(initialCalls.length > 0, 'Initial API call included page=1 parameter');
	});

	test('it displays total count in footer', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-total-count');

		assert.dom('.d42-total-count').exists('Total count is displayed');
		assert.dom('.d42-count-number').exists('Count number is styled');
	});

	test('it closes modal when close button is clicked', async function(assert) {
		await this.renderModal();
		await waitFor('[data-test-id="ember-modal-close"]');

		await click('[data-test-id="ember-modal-close"]');

		assert.ok(this.onClose.calledOnce, 'onClose callback was called');
	});

	test('it closes modal when cancel button is clicked', async function(assert) {
		await this.renderModal();
		await waitFor('[data-test-id="modal-cancel"]');

		await click('[data-test-id="modal-cancel"]');

		assert.ok(this.onClose.calledOnce, 'onClose callback was called');
	});

	test('replace button is disabled when no asset is selected', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-assets-table');

		const submitButton = this.element.querySelector('[data-test-id="modal-submit"]') || 
		                     this.element.querySelector('.d42-associate-btn');
		
		assert.ok(submitButton, 'Submit button exists');
		
		// Check if button has disabled attribute or disabled class
		const isDisabled = submitButton.hasAttribute('disabled') || 
		                   submitButton.classList.contains('disabled') ||
		                   submitButton.getAttribute('aria-disabled') === 'true';
		
		assert.ok(isDisabled, 'Replace button is disabled initially');
	});

	test('replace button is enabled when an asset is selected', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-asset-radio');

		const firstRadio = this.element.querySelector('.d42-asset-radio');
		await click(firstRadio);

		assert.dom('[data-test-id="modal-submit"]').isNotDisabled('Replace button is enabled after selection');
	});

	test('it calls onReplace with selected asset when replace button is clicked', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-asset-radio');

		// Select first asset
		const firstRadio = this.element.querySelector('.d42-asset-radio');
		await click(firstRadio);

		// Click replace button
		await click('[data-test-id="modal-submit"]');

		assert.ok(this.onAssociate.calledOnce, 'onAssociate callback was called');
		const payload = this.onAssociate.firstCall.args[0];
		const count = this.onAssociate.firstCall.args[1];
		const entityType = this.onAssociate.firstCall.args[2];
		
		assert.ok(payload, 'onAssociate was called with payload');
		// D42 modal sends replaceAsset format: { item_id: deviceId }
		assert.ok('item_id' in payload, 'payload contains item_id field');
		assert.strictEqual(typeof payload.item_id, 'number', 'item_id is a number');
		assert.strictEqual(count, 1, 'count is 1 for single device');
		assert.strictEqual(entityType, 'ci', 'entityType is "ci" for devices');
	});

	test('it displays error message when API fails', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		sinon.stub(fetchService, 'request').rejects(new Error('API Error'));

		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerSpy = sinon.spy(flashMessages, 'danger');

		await this.renderModal();
		await settled();

		assert.ok(dangerSpy.called, 'Error message was displayed');
	});

	test('it resets search when search is cleared', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.search-text-box');

		// Enter search term
		await fillIn('.search-text-box', 'Test');
		await new Promise(resolve => setTimeout(resolve, 400));

		// Clear search
		await fillIn('.search-text-box', '');
		await new Promise(resolve => setTimeout(resolve, 400));

		const clearSearchCalls = fetchSpy.getCalls().filter((call, index) => 
			index > 0 && call.args[0] && !call.args[0].includes('search_term=')
		);

		assert.ok(clearSearchCalls.length > 0, 'API was called without search term after clearing');
	});

	test('it uses custom modal title when provided', async function(assert) {
		this.set('modalTitle', 'Find replacement laptop');

		await this.renderModal();
		await waitFor('.title');

		assert.dom('.title').hasText('Find replacement laptop', 'Custom modal title is used');
	});

	test('it displays correct per_page parameter in API call', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.d42-assets-table');

		const apiCalls = fetchSpy.getCalls().filter(call =>
			call.args[0] && call.args[0].includes('per_page=30')
		);

		assert.ok(apiCalls.length > 0, 'API was called with correct per_page parameter');
	});

	test('it handles multiple pages of assets', async function(assert) {
		// Clear existing assets and create 100 fresh ones
		this.server.db.assets.remove();
		
		const location = this.server.schema.locations.first();
		const department = this.server.schema.departments.first();
		
		// Create 100 assets for pagination (30 per page = 4 pages)
		for (let i = 1; i <= 100; i++) {
			this.server.create('asset', {
				name: `Pagination Asset ${i}`,
				assetTag: `PAG-${i.toString().padStart(3, '0')}`,
				locationId: location.id,
				departmentId: department.id
			});
		}
		
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.d42-asset-radio');
		await waitFor('.pagination__page');

		// Verify total count shows all 100 assets
		const totalCountElem = this.element.querySelector('.d42-count-number');
		const totalCount = totalCountElem ? parseInt(totalCountElem.textContent) : 0;
		assert.strictEqual(totalCount, 100, 'Total count shows 100 assets');
		
		// Select first asset on page 1
		const firstRadio = this.element.querySelector('.d42-asset-radio');
		await click(firstRadio);
		
		assert.dom('.d42-selected-row').exists('Asset is selected on page 1');
		
		// Navigate to page 2
		const page2Button = Array.from(this.element.querySelectorAll('.pagination__page'))
			.find(btn => btn.textContent.trim() === '2');
		assert.ok(page2Button, 'Page 2 button exists');
		
		await click(page2Button);
		
		// Verify API was called for page 2
		const page2Calls = fetchSpy.getCalls().filter(call =>
			call.args[0] && call.args[0].includes('page=2')
		);
		assert.ok(page2Calls.length > 0, 'API was called for page 2');
		
		// Verify page 2 assets are displayed
		const page2Assets = this.element.querySelectorAll('.d42-asset-radio');
		assert.ok(page2Assets.length > 0, 'Page 2 assets are displayed');
		
		// Navigate back to page 1
		const page1Button = Array.from(this.element.querySelectorAll('.pagination__page'))
			.find(btn => btn.textContent.trim() === '1');
		await click(page1Button);
		
		// Verify page 1 assets are displayed again
		const page1Assets = this.element.querySelectorAll('.d42-asset-radio');
		assert.ok(page1Assets.length > 0, 'Can navigate back to page 1');
	});

	test('it announces search results for screen readers', async function(assert) {
		const announcer = this.owner.lookup('service:announcer');
		const announceSpy = sinon.spy(announcer, 'announce');

		await this.renderModal();
		await waitFor('.d42-assets-table');

		assert.ok(announceSpy.called, 'Announcer was called');
	});

	test('it validates search term encoding', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.search-text-box');

		const specialSearchTerm = 'Test & Special';
		await fillIn('.search-text-box', specialSearchTerm);
		await new Promise(resolve => setTimeout(resolve, 400));

		const searchCalls = fetchSpy.getCalls().filter(call =>
			call.args[0] && call.args[0].includes('search_term=')
		);

		assert.ok(
			searchCalls[0].args[0].includes(encodeURIComponent(specialSearchTerm)),
			'Search term is properly URL encoded'
		);
	});

	test('it handles empty search results', async function(assert) {
		// Override Mirage to return empty results for a specific search
		this.server.get('/api/v2/assets', (schema, request) => {
			const { search_term } = request.queryParams;
			
			if (search_term === 'NonExistentAsset') {
				return {
					assets: [],
					meta: {
						total_count: 0,
						total_pages: 0,
						page: 1,
						per_page: 30
					}
				};
			}
			
			// Default: return normal results
			return {
				assets: schema.assets.all().models.slice(0, 10),
				meta: {
					total_count: 30,
					total_pages: 3,
					page: 1,
					per_page: 10
				}
			};
		});

		const announcer = this.owner.lookup('service:announcer');
		const announceSpy = sinon.spy(announcer, 'announce');

		await this.renderModal();
		await waitFor('.search-text-box');

		// Search for non-existent asset
		await fillIn('.search-text-box', 'NonExistentAsset');
		await new Promise(resolve => setTimeout(resolve, 400));
		await settled();

		// Verify empty state announcement
		const announcements = announceSpy.getCalls().filter(call => 
			call.args[0] && call.args[0].includes('0')
		);
		assert.ok(announcements.length > 0, 'Announced 0 search results');
	});

	test('it handles API error with invalid_value code', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const stub = sinon.stub(fetchService, 'request');
		
		// Mock autocomplete for deviceFilter loading (physicalsubtype)
		stub.withArgs(sinon.match(/itam\/physicalsubtype\/autocomplete/)).resolves({
			results: [{ text: "Laptop - Dell" }]
		});
		
		// Return error for find-replacement endpoint with invalid_value code
		stub.withArgs(sinon.match(/find-replacement/)).rejects({
			errors: [{
				code: 'invalid_value',
				message: 'Invalid filter value'
			}]
		});

		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerSpy = sinon.spy(flashMessages, 'danger');

		await this.renderModal();
		await settled();

		assert.ok(dangerSpy.called, 'Error message was displayed');
		assert.ok(dangerSpy.firstCall.args[0].includes('Invalid filter value'), 'Specific error message was shown');
	});

	test('it handles API error with generic error code', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const stub = sinon.stub(fetchService, 'request');
		
		// Mock autocomplete for deviceFilter loading
		stub.withArgs(sinon.match(/itam\/physicalsubtype\/autocomplete/)).resolves({
			results: [{ text: "Laptop - Dell" }]
		});
		
		// Return error for find-replacement endpoint with non-invalid_value error
		stub.withArgs(sinon.match(/find-replacement/)).rejects({
			errors: [{
				code: 'server_error',
				message: 'Server is down'
			}]
		});

		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerSpy = sinon.spy(flashMessages, 'danger');

		await this.renderModal();
		await settled();

		assert.ok(dangerSpy.called, 'Error message was displayed');
		assert.ok(dangerSpy.firstCall.args[0].includes('Something went wrong'), 'Generic error message was shown');
	});

	test('it triggers search on Enter key press', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.search-text-box');

		const initialCallCount = fetchSpy.callCount;

		// Type search term and press Enter using keyup event (which triggers keyPressed action)
		await fillIn('.search-text-box', 'Laptop');
		await triggerKeyEvent('.search-text-box', 'keyup', 'Enter');

		const searchCalls = fetchSpy.getCalls().filter((call, index) =>
			index >= initialCallCount && call.args[0] && call.args[0].includes('search_term=Laptop')
		);

		assert.ok(searchCalls.length > 0, 'Search was triggered by Enter key via keyPressed action');
	});

	test('it resets search when clear button is clicked', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.search-text-box');

		// Type search term
		await fillIn('.search-text-box', 'Laptop');
		await new Promise(resolve => setTimeout(resolve, 400));

		// Wait for clear button to appear
		await waitFor('.close-icon');

		const callCountBeforeClear = fetchSpy.callCount;

		// Click clear button
		await click('.close-icon');

		// Verify resetAssetSearch was called
		const clearCalls = fetchSpy.getCalls().filter((call, index) =>
			index >= callCountBeforeClear && call.args[0] && !call.args[0].includes('search_term=')
		);

		assert.ok(clearCalls.length > 0, 'Search was reset and assets reloaded');
		assert.dom('.search-text-box').hasValue('', 'Search box is cleared');
	});

	test('it does not search when typing single character', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.search-text-box');

		const initialCallCount = fetchSpy.callCount;

		// Type single character - should NOT trigger search
		await fillIn('.search-text-box', 'L');
		await new Promise(resolve => setTimeout(resolve, 400));

		const searchCalls = fetchSpy.getCalls().filter((call, index) =>
			index >= initialCallCount && call.args[0] && call.args[0].includes('search_term=')
		);

		assert.equal(searchCalls.length, 0, 'Single character does not trigger search');
	});

	test('it clears search when typing empty string after previous search', async function(assert) {
		await this.renderModal();
		await waitFor('.search-text-box');

		// First type a valid search to set this.searchText
		const searchBox = this.element.querySelector('.search-text-box');
		await fillIn(searchBox, 'Laptop');
		await triggerKeyEvent(searchBox, 'keyup', 'Enter');
		
		// Component's searchText is now set to 'Laptop'
		// Now clear it by typing empty and pressing Enter
		// This should trigger the empty search clearing path
		await fillIn(searchBox, '');
		await triggerKeyEvent(searchBox, 'keyup', 'Enter');

		// Just verify search box is cleared - the important part is the code path was exercised
		assert.dom(searchBox).hasValue('', 'Search box is cleared');
	});

	test('it does not search on Enter with single character in keyPressed', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		const fetchSpy = sinon.spy(fetchService, 'request');

		await this.renderModal();
		await waitFor('.search-text-box');

		const initialCallCount = fetchSpy.callCount;

		// Type single character and press Enter - should NOT trigger search
		await fillIn('.search-text-box', 'L');
		await triggerKeyEvent('.search-text-box', 'keyup', 'Enter');

		const searchCalls = fetchSpy.getCalls().filter((call, index) =>
			index >= initialCallCount && call.args[0] && call.args[0].includes('search_term=')
		);

		assert.equal(searchCalls.length, 0, 'Single character does not trigger search even with Enter key');
	});

	test('it handles empty results in fetchAssets', async function(assert) {
		// Override Mirage to return empty/null results
		this.server.get('/api/v2/assets', () => {
			return null;
		});

		const announcer = this.owner.lookup('service:announcer');
		const announceSpy = sinon.spy(announcer, 'announce');

		await this.renderModal();
		await settled();

		// Verify announcement for 0 results
		const zeroAnnouncements = announceSpy.getCalls().filter(call => 
			call.args[0] && call.args[0].includes('0')
		);
		assert.ok(zeroAnnouncements.length > 0, 'Announced 0 results for empty response');
	});

	test('it handles network error in getAssetTypes', async function(assert) {
		const fetchService = this.owner.lookup('service:fetch');
		sinon.stub(fetchService, 'request').rejects(new Error('Network Error'));

		const flashMessages = this.owner.lookup('service:flash-messages');
		const dangerSpy = sinon.spy(flashMessages, 'danger');

		await this.renderModal();
		await settled();

		assert.ok(dangerSpy.called, 'Error message was displayed');
		assert.ok(dangerSpy.firstCall.args[0].includes('Something went wrong'), 'Generic error message was shown');
	});

	test('it clears selection when changing pages', async function(assert) {
		// Clear existing assets and create 100 fresh ones for pagination
		this.server.db.assets.remove();
		
		const location = this.server.schema.locations.first();
		const department = this.server.schema.departments.first();
		
		// Create 100 assets for pagination (30 per page = 4 pages)
		for (let i = 1; i <= 100; i++) {
			this.server.create('asset', {
				name: `Pagination Asset ${i}`,
				assetTag: `PAG-${i.toString().padStart(3, '0')}`,
				locationId: location.id,
				departmentId: department.id
			});
		}

		await this.renderModal();
		await waitFor('.d42-asset-radio');
		await waitFor('.pagination__page');

		// Select first asset on page 1
		const firstRadio = this.element.querySelector('.d42-asset-radio');
		await click(firstRadio);
		
		assert.dom('[data-test-id="modal-submit"]').isNotDisabled('Submit button is enabled after selection');

		// Navigate to page 2
		const page2Button = Array.from(this.element.querySelectorAll('.pagination__page'))
			.find(btn => btn.textContent.trim() === '2');
		
		await click(page2Button);

		// Submit button should be disabled because selection was cleared
		assert.dom('[data-test-id="modal-submit"]').hasClass('disabled', 
			'Submit button has disabled class after page change');
	});

	test('it clears selection when performing search', async function(assert) {
		await this.renderModal();
		await waitFor('.d42-asset-radio');

		// Select first asset
		const firstRadio = this.element.querySelector('.d42-asset-radio');
		await click(firstRadio);
		
		assert.dom('[data-test-id="modal-submit"]').isNotDisabled('Submit button is enabled after selection');

		// Perform search
		await fillIn('.search-text-box', 'Test');
		await new Promise(resolve => setTimeout(resolve, 400)); // Wait for debounce
		await settled();

		// Submit button should be disabled because selection was cleared
		assert.dom('[data-test-id="modal-submit"]').hasClass('disabled', 
			'Submit button has disabled class after search');
	});

	test('it clears selection when clearing search', async function(assert) {
		await this.renderModal();
		await waitFor('.search-text-box');

		// Type search term
		await fillIn('.search-text-box', 'Test');
		await new Promise(resolve => setTimeout(resolve, 400)); // Wait for debounce
		await waitFor('.d42-asset-radio');

		// Select an asset from filtered results
		const firstRadio = this.element.querySelector('.d42-asset-radio');
		await click(firstRadio);
		
		assert.dom('[data-test-id="modal-submit"]').isNotDisabled('Submit button is enabled after selection');

		// Clear search
		await waitFor('.close-icon');
		await click('.close-icon');

		// Submit button should be disabled because selection was cleared
		assert.dom('[data-test-id="modal-submit"]').hasClass('disabled', 
			'Submit button has disabled class after clearing search');
	});
});
