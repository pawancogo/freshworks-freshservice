import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	fetchD42FilterCategoryName,
	buildD42FulfillmentUrl,
	fetchD42SoftwareDetails
} from 'freshservice/utils/device42-utils';

module('Unit | Utility | device42-utils', function (hooks) {
	setupTest(hooks);

	module('fetchD42FilterCategoryName', function () {
		test('returns intl translation for type_id 1 (unknown)', async function (assert) {
			const intl = { t: (key) => (key === 'fs.d42.ci_type.options.unknown' ? 'Unknown' : key) };
			const fetchService = { request: () => Promise.resolve({}) };
			const requestedItem = { device_type_id: 1 };
			const result = await fetchD42FilterCategoryName(requestedItem, fetchService, intl);
			assert.equal(result, 'Unknown');
		});

		test('returns intl translation for type_id 2 (physical)', async function (assert) {
			const intl = { t: (key) => (key === 'fs.d42.ci_type.options.physical' ? 'Physical' : key) };
			const fetchService = { request: () => Promise.resolve({}) };
			const requestedItem = { device_type_id: 2 };
			const result = await fetchD42FilterCategoryName(requestedItem, fetchService, intl);
			assert.equal(result, 'Physical');
		});

		test('returns intl translation for type_id 3 (virtual)', async function (assert) {
			const intl = { t: (key) => (key === 'fs.d42.ci_type.options.virtual' ? 'Virtual' : key) };
			const fetchService = { request: () => Promise.resolve({}) };
			const requestedItem = { device_type_id: 3 };
			const result = await fetchD42FilterCategoryName(requestedItem, fetchService, intl);
			assert.equal(result, 'Virtual');
		});

		test('returns intl translation for type_id 4 (cluster)', async function (assert) {
			const intl = { t: (key) => (key === 'fs.d42.ci_type.options.cluster' ? 'Cluster' : key) };
			const fetchService = { request: () => Promise.resolve({}) };
			const requestedItem = { device_type_id: 4 };
			const result = await fetchD42FilterCategoryName(requestedItem, fetchService, intl);
			assert.equal(result, 'Cluster');
		});

		test('returns null when API request fails (catch block)', async function (assert) {
			const intl = { t: (key) => key };
			const fetchService = {
				request: () => Promise.reject(new Error('Network error'))
			};
			// physicalsubtype_id triggers API path (not type_id), so fetch runs and catch returns null
			const requestedItem = { physicalsubtype_id: 10 };
			const result = await fetchD42FilterCategoryName(requestedItem, fetchService, intl);
			assert.strictEqual(result, null);
		});

		test('returns data.name when API request succeeds for non-type_id filter (physicalsubtype_id)', async function (assert) {
			assert.expect(2);
			const intl = { t: (key) => key };
			const fetchService = {
				request: (url) => {
					assert.ok(url.includes('physical_subtypes'), 'calls physical_subtypes endpoint');
					return Promise.resolve({ name: 'Rack Server' });
				}
			};
			const requestedItem = { physicalsubtype_id: 99 };
			const result = await fetchD42FilterCategoryName(requestedItem, fetchService, intl);
			assert.strictEqual(result, 'Rack Server');
		});
	});

	module('buildD42FulfillmentUrl', function () {
		test('includes id NOT IN filter when ticket has associatedCisAndServicesIds.devices', function (assert) {
			const requestedItem = {};
			const ticketModel = {
				associatedCisAndServicesIds: {
					devices: [10, 20, 30]
				}
			};
			const url = buildD42FulfillmentUrl(requestedItem, ticketModel);
			assert.ok(url.includes('filter='), 'URL has filter param');
			assert.ok(url.includes(encodeURIComponent('id NOT IN (10, 20, 30)')), 'URL excludes associated device ids');
		});

		test('includes both device exclusion and requested item filter when both present', function (assert) {
			const requestedItem = { device_type_id: 2 };
			const ticketModel = {
				associatedCisAndServicesIds: {
					devices: [5]
				}
			};
			const url = buildD42FulfillmentUrl(requestedItem, ticketModel);
			assert.ok(url.includes(encodeURIComponent('id NOT IN (5)')), 'URL excludes device 5');
			assert.ok(url.includes(encodeURIComponent('type_id=2')), 'URL includes requested item filter');
		});

		test('includes name CONTAINS filter when searchTerm is provided', function (assert) {
			const requestedItem = {};
			const url = buildD42FulfillmentUrl(requestedItem, null, 'laptop');
			assert.ok(url.includes('filter='), 'URL has filter param');
			assert.ok(
				url.includes(encodeURIComponent('name CONTAINS ("laptop")')),
				'URL includes search term filter'
			);
		});
	});

	module('fetchD42SoftwareDetails', function () {
		test('returns first result when response has results', async function (assert) {
			const fetchService = {
				request: () => Promise.resolve({
					results: [
						{ id: 1, name: 'Test Software', version: '1.0' }
					]
				})
			};
			const result = await fetchD42SoftwareDetails(1, fetchService);
			assert.deepEqual(result, { id: 1, name: 'Test Software', version: '1.0' });
		});

		test('returns null when response has no results', async function (assert) {
			const fetchService = {
				request: () => Promise.resolve({ results: [] })
			};
			const result = await fetchD42SoftwareDetails(1, fetchService);
			assert.strictEqual(result, null);
		});

		test('returns null when response has null/undefined results', async function (assert) {
			const fetchService = {
				request: () => Promise.resolve({})
			};
			const result = await fetchD42SoftwareDetails(1, fetchService);
			assert.strictEqual(result, null);
		});

		test('shows flash and returns null on fetch error when flashMessages and intl provided', async function (assert) {
			assert.expect(2);
			const flashMessages = { danger: (msg) => { assert.ok(msg, 'danger called with message'); } };
			const intl = { t: (key) => key };
			const fetchService = {
				request: () => Promise.reject(new Error('Network error'))
			};
			const result = await fetchD42SoftwareDetails(1, fetchService, flashMessages, intl);
			assert.strictEqual(result, null);
		});
	});
});
