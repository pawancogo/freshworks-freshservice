import Service, { inject as service } from '@ember/service';
import ENV from 'freshservice/config/environment';
import { assign } from '@ember/polyfills';
import fetch from 'fetch';
import { jsonStringify } from 'freshservice/utils/common';
import { LOCALE_MAPPING } from 'freshservice/constants/locales';
import window from 'ember-window-mock';

export default class FetchService extends Service {
	@service currentUser;
	@service currentAccount;
	@service reloadModels;

	contentType = 'application/json; charset=utf-8'; // can override in request call.

	// Currently configured only for API V2 apis by default ('/api/_/')
	get host() {
		return (ENV.environment === 'development') ? `${ENV.APP.hostURL}/api/_/` : '/api/_/';
	}

	get headers() {
		let headers = {};
		const locale = this.currentUser.language || this.currentAccount.language || 'en';
		headers['X-CSRF-Token'] = this.currentAccount.getCsrfToken();
		headers['Content-Type'] = this.contentType;
		headers['Accept-Language'] = LOCALE_MAPPING[locale];
		return headers;
	}

	get options() {
		return {
			method: 'GET',
			credentials: 'include',
			timeout: 20000,
			headers: this.headers,
			body: null
		};
	}

	getHost(module) {
		if(ENV.environment === 'development' && module && ENV?.APP?.microservices[module]?.url) {
			return `${ENV.APP.microservices[module].url}/api/_/`;
		}
		return this.host;
	}

	addDevelopmentHeaders(module, headers) {
		if(ENV.environment === 'development' && module && ENV?.APP?.microservices[module]?.headers) {
			return { ...headers, ...ENV.APP.microservices[module].headers};
		}
		return headers;
	}

	request(url, options, isPublicUrl, module) {
		let fetchURL = isPublicUrl ? url : `${this.getHost(module)}${url}`;

		let defaultOptions = this.options;

		// safe merge headers
		if (options?.headers) {
			options.headers = { ...defaultOptions.headers, ...options.headers };
		}

		let mergedOptions = assign({}, defaultOptions, options);

		//For local development with microservices, adding of additional headers, ex: Authorization etc
		mergedOptions.headers = this.addDevelopmentHeaders(module, mergedOptions.headers);

		if (mergedOptions.method !== 'GET' && mergedOptions.body) {
			mergedOptions.body = jsonStringify(mergedOptions.body);
		}

		return fetch(fetchURL, mergedOptions).then(async (response) => {
			let resp;
			// remove response body in case of empty response to avoid parse error
			if (response.status === 204) {
				resp = "";
			} else if (response.status >= 200 && response.status < 300) { // Throw error if http status not in range 200 - 300
				try {
					this.reloadModels.handleDataVersionChanges(response.headers);

					// until await is added it returns the promise, where it can fail later if there was no response
					resp = isPublicUrl ? response : await response?.json();
				} catch {
					resp = ""
				}
			} else {
				let error = new Error(response.statusText);
				resp = response.json().then(function(data) {
					if(data?.code === 'day_pass_not_available') {
						// If daypass is not available, reload the ember page to recheck auth logic and redirect to relevant page
						window.location.reload();
						return;
					}
					Object.assign(error, data);
					throw error;
				});
			}
			return resp;
		});
	}
}
