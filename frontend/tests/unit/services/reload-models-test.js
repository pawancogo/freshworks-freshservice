import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { settled } from '@ember/test-helpers';
import Response from 'ember-cli-mirage/response';
import sinon from 'sinon';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { task, timeout } from 'ember-concurrency';
import Service from '@ember/service';
import { get, set } from '@ember/object';
import { stubServiceWorker } from 'freshservice/tests/lib/stub-service-worker';
import SwCacheMock from 'freshservice/tests/lib/stub-sw-cache-storage';

const SW_CACHE_NAME = 'FS-api-cache-1';

const swCacheMock = new SwCacheMock();

const mockCache = {
	open: async () => swCacheMock,
	...swCacheMock
};

class MockMFService extends Service {
  
	@task(function* () {
	  yield timeout(50);
	}).restartable() fetchModuleFields;

	mostRecentWSForModule = { ticket : 2, problem : 2 }

}

const mockReqRes = (apiPath) => ({
	request: new Request(`http://localhost.freshservice-dev.com:7357/api/_/${apiPath}`),
	response: new Response({}, { status: 200, statusText: 'ok'})
})

module('Unit | Service | reload-models', function (hooks) {
	setupTest(hooks);
	setupMirage(hooks);

	let reloadModels;

	hooks.afterEach(function () {
		localStorage.removeItem('current-locale');
	});

	async function setupCurrentAccount(isMultiWorkspaceMode) {
		stubCurrentAccount({
			isMultiWorkspaceMode: isMultiWorkspaceMode
		});
	}

	// 1.
	test('Should check if response headers are being inspected for data-version header changes', async function (assert) {
		await setupCurrentAccount(false);
		reloadModels = this.owner.lookup('service:reload-models');

		set(reloadModels, 'accountDataVersion', 1);
		set(reloadModels, 'currentLocale', 'en');
		const mockDataVersion = Date.now();
		const { headers: mockHeaders } = new Response(200, { 'X-Account-Data-Version': mockDataVersion }, {});

		await reloadModels.handleDataVersionChanges(mockHeaders);

		assert.equal(reloadModels.accountDataVersion, mockDataVersion);
		assert.equal(reloadModels.currentLocale, 'en');
	});

	// 2.
	test('Should not check for data-version header changes if the response is from SW cache', async function (assert) {
		await setupCurrentAccount(false);
		reloadModels = this.owner.lookup('service:reload-models');

		set(reloadModels, 'accountDataVersion', 1);
		set(reloadModels, 'currentLocale', 'en');

		const TEST_USER = {
			language: 'fr',
		};
		stubCurrentUser(TEST_USER);

		const mockDataVersion = Date.now();
		const { headers: mockHeaders } = new Response(200, { 'X-Account-Data-Version': mockDataVersion, 'from-sw': 'true' }, {});

		await reloadModels.handleDataVersionChanges(mockHeaders);

		assert.notEqual(reloadModels.accountDataVersion, mockDataVersion);
		assert.notEqual(reloadModels.currentLocale, 'fr');
	});

	// 3.
	test('Should prioritise the URL list to cache reset based on recently visited module and WS', async function (assert) {
		await setupCurrentAccount(true);
		reloadModels = this.owner.lookup('service:reload-models');

		const mockCurrentDataVersion = 'VjIveyJURiI6IjE2ODQ3MzExMDUuMjIxNzM3MiIsIkFHIjoiMTY4NDczMTEwNS4yNzEwODQiLCJQRiI6IjE2ODQ3MzExMDUuMDY2Mjk2NyJ9';
		const mockActualDataVersion = 'VjIveyJURiI6IjE2ODQ3MzExMDUuMjIxNzM3MSIsIkFHIjoiMTY4NDczMTEwNS4yNzEwODMiLCJQRiI6IjE2ODQ3MzExMDUuMDY2Mjk2NiJ9';

		set(reloadModels, 'accountDataVersion', mockCurrentDataVersion);
		set(reloadModels, 'currentLocale', 'en');


		Object.defineProperty(window, 'caches', {
			value: mockCache,
			configurable: true
		});

		let FSSWCache = await window.caches.open(SW_CACHE_NAME);

		const APIs = ['ws/1/ticket_form_fields', 'bootstrap/agents_groups', 'ws/2/ticket_form_fields', 'ws/2/problem_form_fields'];
	       
		APIs.forEach((api) => {
			let mock = mockReqRes(api);
			FSSWCache.put(mock.request, mock.response);
		});

		let moduleFieldService = this.owner.lookup('service:module-fields');
		set(moduleFieldService, 'mostRecentWSForModule', { ticket : 2, problem : 2 } );
		set(moduleFieldService, 'recentlyVisitedSWCachedModule', 'problem' );

		let prioritisedUrlList = await reloadModels._getUrlListToCacheReset(false, mockCurrentDataVersion, mockActualDataVersion);

		assert.equal(prioritisedUrlList[1], 'http://localhost.freshservice-dev.com:7357/api/_/ws/2/problem_form_fields');

		FSSWCache.deleteAll();
	});

	// 4.
	test('Should prioritise the URL list to cache reset based on recently visited module for single ESM account', async function (assert) {
		await setupCurrentAccount(false);
		reloadModels = this.owner.lookup('service:reload-models');

		set(reloadModels, 'accountDataVersion', '1');
		set(reloadModels, 'currentLocale', 'en');

		const mockDataVersion = 'VjIveyJURiI6IjE2ODQ3MzExMDUuMjIxNzM3MSIsIkFHIjoiMTY4NDczMTEwNS4yNzEwODMiLCJQRiI6IjE2ODQ3MzExMDUuMDY2Mjk2NiJ9';

		Object.defineProperty(window, 'caches', {
			value: mockCache,
			configurable: true
		});

		let FSSWCache = await window.caches.open(SW_CACHE_NAME);

		const APIs = ['ticket_form_fields', 'bootstrap/agents_groups', 'problem_form_fields'];
	       
		APIs.forEach((api) => {
			let mock = mockReqRes(api);
			FSSWCache.put(mock.request, mock.response);
		});

		let moduleFieldService = this.owner.lookup('service:module-fields');
		set(moduleFieldService, 'recentlyVisitedSWCachedModule', 'problem' );

		let prioritisedUrlList = await reloadModels._getUrlListToCacheReset(false, '1', mockDataVersion);

		assert.equal(prioritisedUrlList[1], 'http://localhost.freshservice-dev.com:7357/api/_/problem_form_fields');

		FSSWCache.deleteAll();
	});

	// 5.
	test('Should prioritise agent groups url above all other urls for cache reset mechanism', async function (assert) {
		await setupCurrentAccount(true);
		reloadModels = this.owner.lookup('service:reload-models');

		set(reloadModels, 'accountDataVersion', '1');
		set(reloadModels, 'currentLocale', 'en');

		const mockDataVersion = 'VjIveyJURiI6IjE2ODQ3MzExMDUuMjIxNzM3MSIsIkFHIjoiMTY4NDczMTEwNS4yNzEwODMiLCJQRiI6IjE2ODQ3MzExMDUuMDY2Mjk2NiJ9';
		Object.defineProperty(window, 'caches', {
			value: mockCache,
			configurable: true
		});

		let FSSWCache = await window.caches.open(SW_CACHE_NAME);

		const APIs = ['ws/1/ticket_form_fields', 'bootstrap/agents_groups', 'ws/2/ticket_form_fields'];
	       
		APIs.forEach((api) => {
			let mock = mockReqRes(api);
			FSSWCache.put(mock.request, mock.response);
		});

		let moduleFieldService = this.owner.lookup('service:module-fields');
		set(moduleFieldService, 'mostRecentWSForModule', { ticket : 2, problem : 2 } );
		set(moduleFieldService, 'recentlyVisitedSWCachedModule', 'problem' );

		let prioritisedUrlList = await reloadModels._getUrlListToCacheReset(false, '1', mockDataVersion );

		assert.equal(prioritisedUrlList[0], 'http://localhost.freshservice-dev.com:7357/api/_/bootstrap/agents_groups');

		FSSWCache.deleteAll();
	});

	// 6.
	test('Should clear all the URLs in case of version upgrade', async function (assert) {
		await setupCurrentAccount(true);
		reloadModels = this.owner.lookup('service:reload-models');

		const mockCurrentDataVersion = 'VjIveyJURiI6IjE2ODQ3MzExMDUuMjIxNzM3MSIsIkFHIjoiMTY4NDczMTEwNS4yNzEwODMiLCJQRiI6IjE2ODQ3MzExMDUuMDY2Mjk2NiJ9';
		const mockActualDataVersion = 'VjMveyJURiI6IjE2ODQ3MzExMDUuMjIxNzM3MSIsIkFHIjoiMTY4NDczMTEwNS4yNzEwODMiLCJQRiI6IjE2ODQ3MzExMDUuMDY2Mjk2NiJ9';
		
		set(reloadModels, 'accountDataVersion', mockCurrentDataVersion);
		set(reloadModels, 'currentLocale', 'en');

		Object.defineProperty(window, 'caches', {
			value: mockCache,
			configurable: true
		});

		let FSSWCache = await window.caches.open(SW_CACHE_NAME);

		const APIs = ['ws/1/ticket_form_fields', 'bootstrap/agents_groups', 'ws/2/ticket_form_fields'];
	       
		APIs.forEach((api) => {
			let mock = mockReqRes(api);
			FSSWCache.put(mock.request, mock.response);
		});

		let prioritisedUrlList = await reloadModels._getUrlListToCacheReset(false, mockCurrentDataVersion, mockActualDataVersion);

		assert.equal(prioritisedUrlList.length, 3);

		FSSWCache.deleteAll();
	});

	// 7.
	test('Should clear all the URLs in case of locale change', async function (assert) {
		await setupCurrentAccount(true);
		reloadModels = this.owner.lookup('service:reload-models');

		Object.defineProperty(window, 'caches', {
			value: mockCache,
			configurable: true
		});

		let FSSWCache = await window.caches.open(SW_CACHE_NAME);

		const APIs = ['ws/1/ticket_form_fields', 'bootstrap/agents_groups', 'ws/2/ticket_form_fields'];
	       
		APIs.forEach((api) => {
			let mock = mockReqRes(api);
			FSSWCache.put(mock.request, mock.response);
		});

		let prioritisedUrlList = await reloadModels._getUrlListToCacheReset(true);

		assert.equal(prioritisedUrlList.length, 3);

		FSSWCache.deleteAll();
	});

	// 8.
	test('Check service worker side msg reception case', async function (assert) {
		await setupCurrentAccount(false);
		reloadModels = this.owner.lookup('service:reload-models');

		const done = assert.async();
		const stubOptions = {
			postCallback: ({ type }) => {
				assert.equal(type, 'sync', `SW received type='sync' param to clear and refill its cache, as expected`);
				done();
			}
		};
		stubServiceWorker(stubOptions);

		reloadModels._triggerSWCacheResetAndRefill();
	});

	//9.
	test('Check service worker controller side msg reception case', async function (assert) {
		await setupCurrentAccount(false);
		reloadModels = this.owner.lookup('service:reload-models');

		const done = assert.async();
		const stubOptions = {
			withController: true,
			postCallback: ({ type }) => {
				assert.equal(type, 'sync', `SW controller received type='sync' param to clear and refill its cache, as expected`);
				done();
			}
		};
		stubServiceWorker(stubOptions);
		
		reloadModels._triggerSWCacheResetAndRefill();
	});

});
