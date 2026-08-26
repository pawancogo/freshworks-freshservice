import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import {
	transformD42Response,
	mergeD42Ids,
	transformToD42SelectedRecords,
	extractIdsFromAssociatedCisAndServicesIds,
	transformAssetsToModelFormat,
	transformToD42ModelFormatWithObjects,
	fetchD42ConfigItems
} from 'freshservice/utils/d42-ci-helper';

module('Unit | Utility | d42-ci-helper', function (hooks) {
	setupTest(hooks);
	module('transformD42Response', function () {
		test('returns empty array when response has no CI keys', function (assert) {
			const result = transformD42Response({});
			const isArrayLike = Array.isArray(result) || (result && result.toArray);
			assert.true(isArrayLike, 'returns array-like');
			assert.equal((result.toArray ? result.toArray() : result).length, 0);
		});

		test('transforms assets from response and preserves original fields', function (assert) {
			const response = {
				assets: [
					{ asset_id: 101, name: 'Laptop 1', department_name: 'IT', location_name: 'Floor 2', user_name: 'John' }
				]
			};
			const result = transformD42Response(response);
			const arr = result.toArray ? result.toArray() : result;
			assert.equal(arr.length, 1);
			assert.equal(arr[0].id, 101);
			assert.equal(arr[0].name, 'Laptop 1');
			assert.equal(arr[0].category, 'Asset');
			assert.equal(arr[0].apiKey, 'assets');
			assert.equal(arr[0].item_department_name, 'IT');
			assert.equal(arr[0].item_location_name, 'Floor 2');
			assert.equal(arr[0].asset_id, 101);
			assert.equal(arr[0].item_name, 'Laptop 1');
		});

		test('transforms devices from response', function (assert) {
			const response = {
				devices: [
					{ device_id: 201, name: 'Server-01' }
				]
			};
			const result = transformD42Response(response);
			const arr = result.toArray ? result.toArray() : result;
			assert.equal(arr.length, 1);
			assert.equal(arr[0].id, 201);
			assert.equal(arr[0].name, 'Server-01');
			assert.equal(arr[0].category, 'Device');
			assert.equal(arr[0].apiKey, 'devices');
		});

		test('transforms resources from response (idField: id, nameField: resource_name)', function (assert) {
			const response = {
				resources: [
					{ id: 301, resource_name: 'VM-1' }
				]
			};
			const result = transformD42Response(response);
			const arr = result.toArray ? result.toArray() : result;
			assert.equal(arr.length, 1);
			assert.equal(arr[0].id, 301);
			assert.equal(arr[0].name, 'VM-1');
			assert.equal(arr[0].category, 'Resource');
			assert.equal(arr[0].apiKey, 'resources');
		});

		test('transforms businessapps from response and maps to Business Service', function (assert) {
			const response = {
				businessapps: [
					{ businessapp_id: 401, name: 'ERP Service', user: { name: 'Admin' } }
				]
			};
			const result = transformD42Response(response);
			const arr = result.toArray ? result.toArray() : result;
			assert.equal(arr.length, 1);
			assert.equal(arr[0].id, 401);
			assert.equal(arr[0].name, 'ERP Service');
			assert.equal(arr[0].category, 'Business Service');
			assert.equal(arr[0].apiKey, 'businessapps');
			assert.equal(arr[0].used_by, 'Admin');
		});

		test('uses item.user.name when user_name is missing', function (assert) {
			const response = {
				assets: [
					{ asset_id: 102, name: 'Laptop 2', user: { name: 'Jane' } }
				]
			};
			const result = transformD42Response(response);
			const arr = result.toArray ? result.toArray() : result;
			assert.equal(arr[0].item_user_name, 'Jane');
			assert.equal(arr[0].used_by, 'Jane');
		});

		test('skips items when id or name is missing', function (assert) {
			const response = {
				assets: [
					{ asset_id: 1, name: 'Valid' },
					{ name: 'No ID' },
					{ asset_id: 2 },
					{ asset_id: 0, name: 'Zero ID' }
				]
			};
			const result = transformD42Response(response);
			const arr = result.toArray ? result.toArray() : result;
			assert.equal(arr.length, 1);
			assert.equal(arr[0].name, 'Valid');
		});

		test('merges multiple CI types into single array', function (assert) {
			const response = {
				assets: [{ asset_id: 1, name: 'A1' }],
				devices: [{ device_id: 2, name: 'D1' }]
			};
			const result = transformD42Response(response);
			const arr = result.toArray ? result.toArray() : result;
			assert.equal(arr.length, 2);
		});
	});

	module('mergeD42Ids', function () {
		test('merges two arrays and removes duplicates', function (assert) {
			const result = mergeD42Ids([1, 2, 3], [2, 3, 4]);
			const arr = result.toArray ? result.toArray() : result;
			assert.deepEqual(arr, [1, 2, 3, 4]);
		});

		test('handles undefined/null existingIds and newIds', function (assert) {
			const result = mergeD42Ids(undefined, [1, 2]);
			const arr = result.toArray ? result.toArray() : result;
			assert.deepEqual(arr, [1, 2]);
			const result2 = mergeD42Ids([1], null);
			const arr2 = result2.toArray ? result2.toArray() : result2;
			assert.deepEqual(arr2, [1]);
		});

		test('filters out null/undefined ids', function (assert) {
			const result = mergeD42Ids([1, null, 2], [undefined, 3]);
			const arr = result.toArray ? result.toArray() : result;
			assert.deepEqual(arr, [1, 2, 3]);
		});

		test('returns empty array when both are empty', function (assert) {
			const result = mergeD42Ids([], []);
			const arr = result.toArray ? result.toArray() : result;
			assert.deepEqual(arr, []);
		});
	});

	module('transformToD42SelectedRecords', function () {
		test('maps associatedAssets by category to devices, assets, resources, services', function (assert) {
			const associatedAssets = [
				{ category: 'Device', id: 10 },
				{ category: 'Asset', id: 20 },
				{ category: 'Resource', id: 30 },
				{ category: 'Business Service', id: 40 }
			];
			const result = transformToD42SelectedRecords(associatedAssets);
			assert.deepEqual(result.devices, [10]);
			assert.deepEqual(result.assets, [20]);
			assert.deepEqual(result.resources, [30]);
			assert.deepEqual(result.services, [40]);
		});

		test('ignores assets without category or id', function (assert) {
			const associatedAssets = [
				{ category: 'Device', id: 10 },
				{ category: 'Unknown', id: 99 },
				{ category: 'Asset' }
			];
			const result = transformToD42SelectedRecords(associatedAssets);
			assert.deepEqual(result.devices, [10]);
			assert.deepEqual(result.assets, []);
		});

		test('handles null/undefined associatedAssets', function (assert) {
			const result = transformToD42SelectedRecords(null);
			assert.deepEqual(result.devices, []);
			assert.deepEqual(result.assets, []);
			assert.deepEqual(result.resources, []);
			assert.deepEqual(result.services, []);
		});
	});

	module('extractIdsFromAssociatedCisAndServicesIds', function () {
		test('returns empty structure when input is null or not object', function (assert) {
			const empty = { devices: [], assets: [], resources: [], services: [] };
			assert.deepEqual(extractIdsFromAssociatedCisAndServicesIds(null), empty);
			assert.deepEqual(extractIdsFromAssociatedCisAndServicesIds(undefined), empty);
			assert.deepEqual(extractIdsFromAssociatedCisAndServicesIds('string'), empty);
		});

		test('extracts primitive IDs from arrays', function (assert) {
			const input = {
				devices: [1, 2],
				assets: [10, 20],
				resources: [100],
				services: [200]
			};
			const result = extractIdsFromAssociatedCisAndServicesIds(input);
			assert.deepEqual(result.devices.toArray ? result.devices.toArray() : result.devices, [1, 2]);
			assert.deepEqual(result.assets.toArray ? result.assets.toArray() : result.assets, [10, 20]);
			assert.deepEqual(result.resources.toArray ? result.resources.toArray() : result.resources, [100]);
			assert.deepEqual(result.services.toArray ? result.services.toArray() : result.services, [200]);
		});

		test('extracts IDs from objects (device_id, asset_id, businessapp_id, id, item_id)', function (assert) {
			const input = {
				devices: [{ device_id: 5 }],
				assets: [{ asset_id: 6 }],
				resources: [{ id: 7 }],
				services: [{ businessapp_id: 8 }]
			};
			const result = extractIdsFromAssociatedCisAndServicesIds(input);
			assert.equal((result.devices.toArray ? result.devices.toArray() : result.devices)[0], 5);
			assert.equal((result.assets.toArray ? result.assets.toArray() : result.assets)[0], 6);
			assert.equal((result.resources.toArray ? result.resources.toArray() : result.resources)[0], 7);
			assert.equal((result.services.toArray ? result.services.toArray() : result.services)[0], 8);
		});

		test('uses business_services key when services not present', function (assert) {
			const input = {
				devices: [],
				assets: [],
				resources: [],
				business_services: [1, 2]
			};
			const result = extractIdsFromAssociatedCisAndServicesIds(input);
			const svc = result.services.toArray ? result.services.toArray() : result.services;
			assert.deepEqual(svc, [1, 2]);
		});

		test('filters out null/undefined extracted ids', function (assert) {
			const input = {
				devices: [{}, { device_id: 1 }],
				assets: []
			};
			const result = extractIdsFromAssociatedCisAndServicesIds(input);
			const dev = result.devices.toArray ? result.devices.toArray() : result.devices;
			assert.deepEqual(dev, [1]);
		});
	});

	module('transformAssetsToModelFormat', function () {
		test('returns empty structure when assets is null or not array', function (assert) {
			const empty = { devices: [], assets: [], resources: [], business_services: [] };
			assert.deepEqual(transformAssetsToModelFormat(null), empty);
			assert.deepEqual(transformAssetsToModelFormat(undefined), empty);
			assert.deepEqual(transformAssetsToModelFormat({}), empty);
		});

		test('groups assets by apiKey and maps businessapps to business_services', function (assert) {
			const assets = [
				{ apiKey: 'devices', id: 1, name: 'D1' },
				{ apiKey: 'assets', id: 2, name: 'A1' },
				{ apiKey: 'businessapps', id: 3, name: 'B1' }
			];
			const result = transformAssetsToModelFormat(assets);
			assert.equal((result.devices.toArray ? result.devices.toArray() : result.devices).length, 1);
			assert.equal((result.assets.toArray ? result.assets.toArray() : result.assets).length, 1);
			assert.equal((result.business_services.toArray ? result.business_services.toArray() : result.business_services).length, 1);
		});

		test('skips assets without apiKey', function (assert) {
			const assets = [
				{ apiKey: 'devices', id: 1 },
				{ id: 2 }
			];
			const result = transformAssetsToModelFormat(assets);
			assert.equal((result.devices.toArray ? result.devices.toArray() : result.devices).length, 1);
		});
	});

	module('transformToD42ModelFormatWithObjects', function () {
		test('maps associatedAssets to full objects by category with business_services key', function (assert) {
			const associatedAssets = [
				{ category: 'Device', id: 10, name: 'D1' },
				{ category: 'Business Service', id: 40, name: 'S1' }
			];
			const result = transformToD42ModelFormatWithObjects(associatedAssets);
			assert.equal(result.devices.length, 1);
			assert.deepEqual(result.devices[0], { category: 'Device', id: 10, name: 'D1' });
			assert.equal(result.business_services.length, 1);
			assert.deepEqual(result.business_services[0], { category: 'Business Service', id: 40, name: 'S1' });
		});

		test('handles null/undefined associatedAssets', function (assert) {
			const result = transformToD42ModelFormatWithObjects(null);
			assert.deepEqual(result.devices, []);
			assert.deepEqual(result.business_services, []);
		});
	});

	module('fetchD42ConfigItems', function () {
		test('returns null when params yield no query params', async function (assert) {
			const fetchService = { request: () => {} };
			const result = await fetchD42ConfigItems(fetchService, {});
			assert.strictEqual(result, null);
		});

		test('calls fetch with correct URL when params have device_ids and asset_ids', async function (assert) {
			assert.expect(2);
			const fetchService = {
				request(url) {
					assert.ok(url.includes('itam/internal/config-items'), 'URL contains config-items endpoint');
					const hasParams = url.includes('devices=') && url.includes('assets=');
					assert.true(hasParams, 'URL contains devices and assets params');
					return Promise.resolve({});
				}
			};
			await fetchD42ConfigItems(fetchService, {
				device_ids: [1, 2],
				asset_ids: [10]
			});
		});

		test('extracts IDs from associated_cis_and_services_ids and builds query', async function (assert) {
			assert.expect(1);
			const fetchService = {
				request(url) {
					const hasD42Params = url.includes('devices=1') || url.includes('assets=');
					assert.true(hasD42Params, 'URL built from associated_cis_and_services_ids');
					return Promise.resolve({});
				}
			};
			await fetchD42ConfigItems(fetchService, {
				associated_cis_and_services_ids: {
					devices: [1],
					assets: [],
					resources: [],
					services: []
				}
			});
		});

		test('extracts IDs from associatedCisAndServicesIds (camelCase) and builds query', async function (assert) {
			assert.expect(1);
			const fetchService = {
				request(url) {
					assert.ok(url.includes('itam/internal/config-items'), 'URL built from camelCase key');
					return Promise.resolve({});
				}
			};
			await fetchD42ConfigItems(fetchService, {
				associatedCisAndServicesIds: {
					devices: [5],
					assets: [],
					resources: [],
					services: []
				}
			});
		});

		test('builds query with all four param types (device_ids, asset_ids, resource_ids, businessapp_ids)', async function (assert) {
			assert.expect(1);
			const fetchService = {
				request(url) {
					const hasAllParams =
						url.includes('devices=') &&
						url.includes('assets=') &&
						url.includes('resources=') &&
						url.includes('businessapps=');
					assert.true(hasAllParams, 'URL includes all CI query params');
					return Promise.resolve({});
				}
			};
			await fetchD42ConfigItems(fetchService, {
				device_ids: [1],
				asset_ids: [2],
				resource_ids: [3],
				businessapp_ids: [4]
			});
		});
	});
});
