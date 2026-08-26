import Service, { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';

const HTTP_REQUEST_PROXY_URL = 'http_request_proxy/fetch';
const INTEGRATED_RESOURCES = '/integrations/integrated_resources/{action}';

export default class NativeIntegrationService extends Service {
	@tracked installedApps = [];
	@tracked appWidgetData = {};

	@service currentAccount;
	@service intl;
	@service('fetch') fetch;
	@service flashMessages;
	@service v1Api;

	// TODO: Remove this and accommodate its logic in isListAppsFetched
	get isListAppsFetchedForTimeEntry() {
		return this.fetchInstalledApplications.lastPerformed && !this.fetchInstalledApplications.lastPerformed.isRunning;
	}

	get isListAppsFetched() {
		return !this.fetchInstalledApplications.isRunning;
	}

	/**
	 * @name fetchInstalledApplications
	 * @description Get all Installed Applications
	 * @param moduleName - 'ticket' | 'problem'
	 */
	@task(function* (moduleName) {
		try {
			const url = `${this.fetch.host}application/${moduleName}_details/list_apps`;
			let installedApps = yield this.fetch.request(url, { method: 'GET' }, true).then(res => res.json());
			this.installedApps = installedApps.widget_data.native_apps_list; // widget_data and native_apps will come from backend for sure.
		}
		catch (e) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}) fetchInstalledApplications;


	isAppInstalled(appName) {
		try {
			return this.installedApps.includes(appName)
		}
		catch (e) {
			return false;
		}
	}

	async createIntegratedResource(applicationId, remoteId, localId, integratableType) {
		let integratedResource = {
			'remote_integratable_id': remoteId,
			'local_integratable_id': localId,
			'local_integratable_type': integratableType
		};
		let bodyJson = {
			'application_id': applicationId,
			'integrated_resource': integratedResource
		};
		let createUrl = this.intl.formatMessage(INTEGRATED_RESOURCES, { action: 'create' });
		let options = {
			method: 'post',
			body: bodyJson
		}
		return await this.fetch.request(`${this.v1Api.domain}${createUrl}`, options, true);
	}

	async deleteIntegratedResource(resourceId) {
		let integratedResource = {
			'id': resourceId
		};
		let bodyJson = {
			'integrated_resource': integratedResource
		};
		let deleteUrl = this.intl.formatMessage(INTEGRATED_RESOURCES, { action: 'delete' });
		let options = {
			method: 'post',
			body: bodyJson
		}
		try {
			return await this.fetch.request(`${this.v1Api.domain}${deleteUrl}`, options, true)?.json();
		}
		catch (e) {
			// To-Do: Revisit
		}

	}

	async fetchIntegratedResource(applicationId, resourceId, resourceType) {
		let fetchUrl = this.v1Api.domain + `${this.intl.formatMessage(INTEGRATED_RESOURCES, { action: 'fetch_remote_integration_id' })}?integrated_resource[local_integratable_id]=${resourceId}&integrated_resource[local_integratable_type]=${resourceType}&application_id=${applicationId}`;
		let isPublicUrl = true;
		let options = {
			method: 'get'
		}
		try {
			let fetchedData = await this.fetch.request(fetchUrl, options, isPublicUrl);
			return await fetchedData?.json();
		}
		catch (e) {
			// To-Do: Revisit
		}
	}

	async getIntegratedResourcesData(app_name, module_id, item_id, hard_refresh = true) {
		/*if hard_refresh is true then always a fresh call to backend to fetch latest data if not fetch from get from tracked variable 'appWidgetData'
		if 'appWidgetData' is also then make fresh call to api and cache the data
		*/
		let getAppsData;
		const make_call = hard_refresh ? true : !hard_refresh ? !this.appWidgetData?.[app_name]?.[module_id]?.[item_id] : false;

		if (make_call) {
			// ex: https://x.freshservice.com/api/_/application/jira/widget?module_id=1&item_id=41908
			const url = `${this.fetch.host}application/${app_name}/widget?module_id=${module_id}&item_id=${item_id}`;

			getAppsData = await this.fetch.request(url, { method: 'GET' }, true).then(res => res.json());

			this.appWidgetData[app_name] = this.appWidgetData?.[app_name] ?? {};
			this.appWidgetData[app_name][module_id] = this.appWidgetData?.[app_name]?.[module_id] ?? {};
			this.appWidgetData[app_name][module_id][item_id] = getAppsData;
		}
		else {
			getAppsData = this.appWidgetData?.[app_name]?.[module_id]?.[item_id] ?? {};
		}
		return getAppsData;
	}

	appendDefaultHeaders(headers) {
		if (!headers) {
			headers = {};
		}
		headers['X-CSRF-Token'] = this.currentAccount.getCsrfToken();
		return headers;
	}

	async proxyRequest(options, payload) {
		let requestData = payload || {};
		let bodyJson = {
			domain: options.domain || '',
			ssl_enabled: options.ssl_enabled || "true"
		}
		if (options.use_server_password) {
			bodyJson = {
				...bodyJson,
				...{
					username: options.username,
					use_server_password: options.use_server_password,
					app_name: options.app_name.toLowerCase().replace(' ', '_')
				}
			}
		}
		requestData = { ...requestData, ...bodyJson };
		let isPublicUrl = false;
		let url = requestData.source_url ? requestData.source_url : HTTP_REQUEST_PROXY_URL;
		let method = requestData.rest_url ? 'post' : requestData.required_keys ? 'post' : 'get';
		let headers = requestData.headers || {};
		let body = requestData || {};
		headers = this.appendDefaultHeaders(headers);
		return await this.fetch.request(url, {
			headers,
			method,
			body
		}, isPublicUrl);
	}

	resetIntegrationData() {
		this.installedApps = [];
		this.appWidgetData = {};
	}
}
