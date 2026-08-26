import { module, test } from 'qunit';
import { setupTest } from 'ember-qunit';
import { setupMirage } from 'ember-cli-mirage/test-support';
import { stubCurrentUser } from 'freshservice/tests/lib/stub-current-user';
import { stubCurrentAccount } from 'freshservice/tests/lib/stub-current-account';
import { stubServiceWorker } from 'freshservice/tests/lib/stub-service-worker';
import { setupSinonSandbox } from 'freshservice/tests/lib/sinon-context';
import SwCacheMock from 'freshservice/tests/lib/stub-sw-cache-storage';

const SW_CACHE_NAME = 'FS-api-cache-1';
const swCacheMock = new SwCacheMock();

const mockCache = {
	open: async () => swCacheMock,
	...swCacheMock
};

module('Unit | Service | Service-worker', function(hooks) {
	setupTest(hooks);
	setupMirage(hooks);
	setupSinonSandbox(hooks);

	hooks.beforeEach(function () {
		stubCurrentUser();
		stubCurrentAccount();
		stubServiceWorker();

		const swService = this.owner.factoryFor('service:service-worker');
		this.service = swService.create();

	});

	// 1. Failure case
	test('Check service worker not supported in the browser case', async function (assert) {
		stubServiceWorker({ skip: true });
		const value = await this.service.browserHasSWSupport;

		assert.notOk(value, `SW communication skipped as expected, as SW was not supported by the browser`);
	});

	// 2. Failure case
	test('Check service worker registration not found in the browser', async function (assert) {
		stubServiceWorker({ skipRegistration: true });
		const value = await this.service.currentSWRegistration;

		assert.notOk(value,`SW communication skipped as expected, as there is no active SW registration present`);
	});

    // 3. 
	test('Subscribing to SW service without unique tag or callback is neglected', async function (assert) {
		this.service.subscribeToSwOnMsg();
		assert.equal(Object.keys(this.service.onMessageListenerHash).length, 0, 'SW service has not accepted subscription without unique tag and callback');
	});

    // 4.
	test('Subscribing/Unsubscribing to SW service with unique tag works as expected ', async function (assert) {
		this.service.subscribeToSwOnMsg('reload-model', function() {});
        assert.equal(Object.keys(this.service.onMessageListenerHash).length, 1, 'SW service has accepted subscription with unique tag and callback');

        this.service.unsubscribeToSwOnMsg('reload-model');
        assert.equal(Object.keys(this.service.onMessageListenerHash).length, 0, 'SW service has unSubscription with unique tag');
	});

	// 5.
	test('Deleting a WS deletes the cache from SW as well ', async function (assert) {
		Object.defineProperty(window, 'caches', {
			value: mockCache,
			configurable: true
		});

		let FSSWCache = await window.caches.open(SW_CACHE_NAME);

		let request1 = new Request('http://localhost.freshservice-dev.com:7357/api/_/ws/1/ticket_form_fields');
		let response1 = new Response({}, { status: 200, statusText: 'ok'});
		FSSWCache.put(request1, response1);

		let request2 = new Request('http://localhost.freshservice-dev.com:7357/api/_/ws/2/ticket_form_fields');
		let response2 = new Response({}, { status: 200, statusText: 'ok'});
		FSSWCache.put(request2, response2);

		let initiallyCachedUrls = await FSSWCache.keys();

		const swService = this.owner.factoryFor('service:service-worker');
		this.swService = swService.create();

		await this.swService.deleteSWCache(2);

		let cachedUrlsAfterWsDeletion = await FSSWCache.keys();
		assert.equal(cachedUrlsAfterWsDeletion.length, (initiallyCachedUrls.length - 1), 'WS related cache has been deleted after WS deletion');

		FSSWCache.deleteAll();
	});

});
