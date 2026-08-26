/* eslint-disable no-console */

import Service, { inject as service } from '@ember/service';
import window from 'ember-window-mock';
import { assert } from '@ember/debug';
import { isPresent } from '@ember/utils';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { jsonStringify } from 'freshservice/utils/common';
import v4 from 'uuid/v4';

// Custom events for posting to service worker
const EVENTS = {
	CUSTOM_FETCH: 'custom-fetch',
	CUSTOM_PUT: 'custom-put'
};

// Localstorage key maps
const KEY_MAP = {
	[EVENTS.CUSTOM_FETCH]: 'pjax-to-ember-with-sw-cache',
	[EVENTS.CUSTOM_PUT]: 'pjax-to-ember-without-sw-cache'
};

/**
 * Interceptor layer to handle pjax & service-worker incompatibility
 *
 * @class
 * @extends Service
 * @description
 *	-	This interceptor service is built to handle cases
 *		where service worker can not intercept, but sw-cache needs to be used/updated for consecutive flows.
 *	- PJAX runs via 'ajax', which service-worker can not intercept
 * 			('fetch' only supported) for reading-from/writing-to its cache.
 *	- This interceptor service is used to handle such cases,
 * 			where a 'custom-fetch from sw-cache' or 'custom-put to sw-cache' has to be handled manually.
 *	- This runs based two LocalStorage flags ('pjax-to-ember-with-sw-cache', 'pjax-to-ember-without-sw-cache')
 * 			which are set during legacy(reloaded)-to-ember pjax transitions in `jquery.pjax.js` file
 *	- Currently being used in `services/module-field.js` & `services/agents-groups.js` files
 *	- Advisable to use only when custom handling of sw-cache is needed. Use with caution.
 *
 *	@example
 *		@service('pjax-service-worker-interceptor') pjaxSWInterceptor;
 *		if(this.pjaxSWInterceptor.canIntercept) {
 *			let options = { urlPath: '/sw-cached-api-endpoint', callback = (payload) => {...} };
 *			this.pjaxSWInterceptor.addInterceptor.perform(options);
 *		}
 */
export default class PjaxServiceWorkerInterceptorService extends Service {
	uniqueServiceId = 'pjax-interceptor';

	@service fetch;
	@service('service-worker') serviceWorkerService;

	@tracked requestsHash = {}; // collects incoming requests

	get canInterceptFetch() {
		const fetchKey = KEY_MAP[EVENTS.CUSTOM_FETCH];
		return window.localStorage.getItem(fetchKey) === 'true';
	}

	get canInterceptPut() {
		const putKey = KEY_MAP[EVENTS.CUSTOM_PUT];
		return window.localStorage.getItem(putKey) === 'true';
	}

	get canIntercept() {
		return this.canInterceptFetch || this.canInterceptPut;
	}

	constructor() {
		super(...arguments);

		const _onMessageFromSW = this._onMessageFromSW.bind(this);
		this.serviceWorkerService.unsubscribeToSwOnMsg(this.uniqueServiceId);
		this.serviceWorkerService.subscribeToSwOnMsg(this.uniqueServiceId, _onMessageFromSW);
	}

	_onMessageFromSW(data) {
		let { type, requestId, payload } = data;

		// Handle only if the current tab was the event initiator
		if (this.requestsHash[requestId]) {
			let { type: requestType, callback } = this.requestsHash[requestId];
			const typeMatches = (type === requestType);

			console.log('Interceptor: Received message from SW for type - ', type);

			if (typeMatches) {
				// Cleanup key and queue entry
				window.localStorage.removeItem(KEY_MAP[requestType]);
				delete this.requestsHash[requestId];

				if (requestType === EVENTS.CUSTOM_PUT) {
					if (payload instanceof Blob) {
						payload.text().then((data) => {
							callback?.(JSON.parse(data));
						});
					}
				} else {
					callback?.(payload);
				}
			}
		} else {
			// skip handling for all other inactive tabs
		}
	}

	_communicateToSW(options) {
		// Map callback with id
		let { requestId, type, callback } = options;
		this.requestsHash[requestId] = { type, callback };

		let addnMsgOptions = {
			url: options.url,
			requestId: options.requestId
		};

		if (options.type === EVENTS.CUSTOM_PUT) {
			addnMsgOptions.payload = options.payload;
		}

		// Manual trigger of cache/nw fetch or cache put on service worker
		return this.serviceWorkerService.postMessageToSW(
			options.type,
			this.uniqueServiceId, 
			addnMsgOptions
		);
	}

	_validateParams(options) {
		assert(
			`'urlPath' is mandatory and is expected to be of type String`,
			isPresent(options.urlPath) && typeof options.urlPath === 'string'
		);
		assert(
			`'callback' is mandatory and is expected to be of type Function`,
			isPresent(options.callback) && typeof options.callback === 'function'
		);
	}

	/**
	 * addInterceptor
	 *
	 * @public
	 * @description Adds both fetch or put interceptor based on flag set
	 * @param {Object} options - {urlPath, callback}
	 */
	@task(function* (options) {
		if (!this.serviceWorkerService.browserHasSWSupport) return false; // No point in continuing. Abort !!

		this._validateParams(options);

		options = { ...options, requestId: v4() };

		const { urlPath, headers={}, callback, requestId } = options;
		const url = `${this.fetch.host}${urlPath}`;

		if (this.canInterceptFetch) {

			const type = 'custom-fetch'; // Force fetch from SW cache
			return yield this._communicateToSW({ url, type, headers, requestId, callback });

		} else if (this.canInterceptPut) {
			const type = 'custom-put'; 	// Force put to SW cache
			let response = yield this.fetch.request(urlPath, { headers });
			let payload = new Blob([jsonStringify(response, null, 2)], { type: 'application/json' });

			return yield this._communicateToSW({ url, type, headers, requestId, payload, callback });
		}
	}) addInterceptor;
}
