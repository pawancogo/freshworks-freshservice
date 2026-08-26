import { module, test } from 'qunit';
import {
	modifiedSearchQuery,
	searchQueryPath,
	fetchFieldValueFromAPI
} from 'freshservice/utils/autocomplete-field';

module('Unit | Utility | autocomplete-field', function () {

	module('modifiedSearchQuery', function () {
		test('returns itamSearchQuery for associated_itam_device_physicalsubtypes', function (assert) {
			const result = modifiedSearchQuery(null, '/test/url', 'search term', 'associated_itam_device_physicalsubtypes');
			
			// Should use 'physicalsubtype' as the search field
			assert.ok(result.term.includes('physicalsubtype'), 'Uses physicalsubtype field for physical subtypes');
			assert.ok(result.term.includes('search term'), 'Includes the search term');
			assert.ok(result.term.includes('contains'), 'Uses contains operator');
			assert.equal(result.url, '/test/url', 'URL is preserved');
		});

		test('returns itamSearchQuery for associated_itam_resources', function (assert) {
			const result = modifiedSearchQuery(null, '/test/url', 'resource search', 'associated_itam_resources');
			
			// Should use 'resource_name' as the search field
			assert.ok(result.term.includes('resource_name'), 'Uses resource_name field for resources');
			assert.ok(result.term.includes('resource search'), 'Includes the search term');
			assert.ok(result.term.includes('contains'), 'Uses contains operator');
			assert.equal(result.url, '/test/url', 'URL is preserved');
		});

		test('returns default name field for other ITAM fields', function (assert) {
			const result = modifiedSearchQuery(null, '/test/url', 'device name', 'associated_itam_devices');
			
			// Should use 'name' as the default search field
			assert.ok(result.term.includes('name'), 'Uses name field as default');
			assert.ok(result.term.includes('device name'), 'Includes the search term');
			assert.ok(result.term.includes('contains'), 'Uses contains operator');
		});

		test('returns unmodified query for non-ITAM fields', function (assert) {
			const result = modifiedSearchQuery(null, '/test/url', 'normal search', 'some_other_field');
			
			assert.equal(result.url, '/test/url', 'URL is unchanged');
			assert.equal(result.term, 'normal search', 'Term is unchanged for non-ITAM fields');
		});
	});

	module('searchQueryPath', function () {
		test('returns "advanced" for DEVICE42 autocomplete fields', function (assert) {
			const result = searchQueryPath('associated_itam_devices');
			assert.equal(result, 'advanced', 'Returns "advanced" for ITAM device field');
		});

		test('returns false for non-DEVICE42 fields', function (assert) {
			const result = searchQueryPath('regular_field');
			assert.false(result, 'Returns false for non-DEVICE42 fields');
		});
	});

	module('fetchFieldValueFromAPI', function () {
		test('returns empty array when URL is empty', async function (assert) {
			// Test with a non-DEVICE42 field that returns empty URL
			const result = await fetchFieldValueFromAPI('non_itam_field', [1, 2, 3]);
			
			assert.deepEqual(result, [], 'Returns empty array when URL is empty');
		});

		test('returns empty array when URL is empty string', async function (assert) {
			// buildAutocompleteFieldUrl returns '' for non-DEVICE42 fields
			const result = await fetchFieldValueFromAPI('some_random_field', [5, 6]);
			
			assert.deepEqual(result, [], 'Returns empty array when URL is empty string');
		});

		test('fetches and transforms field values for ITAM fields', async function (assert) {
			// Mock fetch for this test
			const originalFetch = window.fetch;
			window.fetch = function (url) {
				if (url.includes('/api/_/itam/device/autocomplete')) {
					return Promise.resolve({
						json: () => Promise.resolve({
							results: [
								{ id: 1, text: 'Device 1' },
								{ id: 2, text: 'Device 2' }
							]
						})
					});
				}
				return originalFetch.apply(this, arguments);
			};

			const result = await fetchFieldValueFromAPI('associated_itam_devices', [1, 2]);
			
			assert.equal(result.length, 2, 'Returns 2 results');
			assert.deepEqual(result[0], { id: 1, text: 'Device 1' }, 'First result is correctly transformed');
			assert.deepEqual(result[1], { id: 2, text: 'Device 2' }, 'Second result is correctly transformed');

			// Restore fetch
			window.fetch = originalFetch;
		});

		test('returns empty array when response has no results field', async function (assert) {
			// Mock fetch to return response without results field
			const originalFetch = window.fetch;
			window.fetch = function (url) {
				if (url.includes('/api/_/itam/device/autocomplete')) {
					return Promise.resolve({
						json: () => Promise.resolve({
							// No results field
							data: []
						})
					});
				}
				return originalFetch.apply(this, arguments);
			};

			const result = await fetchFieldValueFromAPI('associated_itam_devices', [1]);
			
			assert.deepEqual(result, [], 'Returns empty array when results field is missing');

			// Restore fetch
			window.fetch = originalFetch;
		});

		test('returns empty array when results is not an array', async function (assert) {
			// Mock fetch to return non-array results
			const originalFetch = window.fetch;
			window.fetch = function (url) {
				if (url.includes('/api/_/itam/device/autocomplete')) {
					return Promise.resolve({
						json: () => Promise.resolve({
							results: 'not an array'
						})
					});
				}
				return originalFetch.apply(this, arguments);
			};

			const result = await fetchFieldValueFromAPI('associated_itam_devices', [1]);
			
			assert.deepEqual(result, [], 'Returns empty array when results is not an array');

			// Restore fetch
			window.fetch = originalFetch;
		});
	});

	module('buildAutocompleteFieldUrl (via fetchFieldValueFromAPI)', function () {
		test('returns empty string for non-DEVICE42 fields', async function (assert) {
			const result = await fetchFieldValueFromAPI('regular_autocomplete_field', [1, 2]);
			
			assert.deepEqual(result, [], 'Non-DEVICE42 field returns empty array via empty URL path');
		});

		test('builds correct URL for DEVICE42 fields', async function (assert) {
			// We can't directly test buildAutocompleteFieldUrl as it's not exported
			// But we can verify the URL is built correctly by mocking fetch and checking the URL
			const originalFetch = window.fetch;
			let capturedUrl = null;
			
			window.fetch = function (url) {
				capturedUrl = url;
				return Promise.resolve({
					json: () => Promise.resolve({ results: [] })
				});
			};

			await fetchFieldValueFromAPI('associated_itam_devices', [22, 33]);
		
			assert.ok(capturedUrl.includes('/api/_/itam/device/autocomplete'), 'Builds correct ITAM device URL');
			assert.ok(capturedUrl.includes('advanced='), 'Includes advanced query parameter');
			assert.ok(capturedUrl.includes('id in'), 'Includes ID condition');
			assert.ok(capturedUrl.includes('%2C'), 'Includes encoded comma in ID values');

			// Restore fetch
			window.fetch = originalFetch;
		});
	});
});
