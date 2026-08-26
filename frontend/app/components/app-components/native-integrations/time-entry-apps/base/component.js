import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { inject as service } from '@ember/service';

import { TIME_ENTRY_ACTIONS, API_METHOD_TYPES } from 'freshservice/constants/mkp-integrations/time-entry-apps/common';
import { API_LIST as freshbooksApi } from 'freshservice/constants/mkp-integrations/time-entry-apps/fresh-books';
import { API_LIST as quickBooksApi } from 'freshservice/constants/mkp-integrations/time-entry-apps/quick-books';
import { API_LIST as workFlowApi, UPDATE_TIME_ENTRY_PAYLOAD } from 'freshservice/constants/mkp-integrations/time-entry-apps/workflow';
import { URL_END_POINTS as harvestApi } from 'freshservice/constants/mkp-integrations/time-entry-apps/harvest';

import TimeUtil from 'freshservice/utils/time-util';

let apps = {};

export default class extends Component {
	@service intl;
	@service fetch;
	@service moment;
	@service flashMessages;
	@service('native-integration') nativeAppService;

	appData = {};

	constructor() {
		super(...arguments);
		apps = {};
	}

	handleValidate = async () => {
		const validationStates = [];
		if (!Object.keys(apps).length) return true;
		// eslint-disable-next-line 
		for (const appName in apps) {
			let status = false;
			if (apps[appName]?.validate) {
				status = await apps[appName].validate();
			}
			validationStates.push(status);
		}
		return validationStates.filter((status) => !!status).length === Object.keys(apps).length;
	}

	/*to register app entry in base component */
	registerSelf(name, inst) {
		if (inst && !apps[name]) {
			apps[name] = inst;
		}
	}

	/*to delete app entry from base component */
	unRegisterSelf(name) {
		delete apps[name];
	}

	/*will be called on create of time sheet api call is success */
	async saveNativeAppsOnCreate(timeEntry) {
		const appStatus = [];
		// eslint-disable-next-line 
		for (let appName in apps) {
			if (apps[appName]?.saveOnCreate) {
				appStatus.push(apps[appName].saveOnCreate(timeEntry));
			}
		}
		return appStatus;
	}

	/*will be called on update of time sheet api call is success */
	async saveNativeAppsOnUpdate(timeEntry) {
		const appStatus = [];
		// eslint-disable-next-line 
		for (let appName in apps) {
			if (apps[appName]?.saveOnUpdate) {
				appStatus.push(apps[appName].saveOnUpdate(timeEntry));
			}
		}
		return appStatus;
	}

	/*will be called when task is updated in time sheet form */
	updateTaskInNativeApps() {
		// eslint-disable-next-line 
		for (let appName in apps) {
			if (apps[appName]?.updateTaskField) {
				apps[appName].updateTaskField();
			}
		}
	}

	@(task(function* (...params) {
		try {
			const [appName, ticket, moduleId] = params;

			const id = ticket?.id;
			const { widget_data = {} } = yield this.nativeAppService.getIntegratedResourcesData(appName, moduleId, id, false);
			
			return widget_data;
		} catch (e) {
			return {};
		}

	})) loadWidgetData;

	@(task(function* (...params) {

		const [ticket, timeSheet, operationType, moduleId] = params;

		const { 'app_info': appInfo } = yield this.loadWidgetData.perform('freshbooks', ticket, moduleId);
		const data = appInfo?.integrated_resources ?? [];
		const itemId = this.getItemId(data, timeSheet);
		let urlEndpoint = '';
		let requestPayload = {};

		if (itemId >= 0) {
			if (operationType === TIME_ENTRY_ACTIONS.toggle) {
				requestPayload = {
					method: API_METHOD_TYPES.post,
					body: {
						freshbooks: {
							time_entry: {
								time_entry_id: data[itemId].remote_integratable_id,
								duration: TimeUtil.convertStringToHours(timeSheet.timeSpent),
								date: timeSheet.executedAt,
								started_at: timeSheet.executedAt,
								note: `${appInfo?.configs?.freshbooks_note ?? ''} ${timeSheet?.note ?? ''}`,
								billable: timeSheet?.billable ?? false
							}
						}
					}
				}
				urlEndpoint = freshbooksApi.edit
			}
			else {
				requestPayload = {
					method: API_METHOD_TYPES.post,
					body: {
						time_entry_id: data[itemId].remote_integratable_id
					}

				}
				urlEndpoint = freshbooksApi.delete;
			}

			this.fetch.request(urlEndpoint, requestPayload, false);
		}
	})) handleFreshBooks;

	@(task(function* (...params) {
		const [ticket, timeSheet, operationType, moduleId] = params;

		const { 'app_info': appInfo } = yield this.loadWidgetData.perform('quickbooks', ticket, moduleId);
		const data = appInfo?.integrated_resources ?? [];
		const itemId = this.getItemId(data, timeSheet);
		const appId = appInfo?.configs?.company_id ?? -1;
		
		if (itemId >= 0) {
			const { 'access_token': accessToken } = yield this.fetch
				.request(`${window.location.origin}/${quickBooksApi.access_token}`, { method: API_METHOD_TYPES.get }, true)
				.then((res) => res.json());
			const options = {
				domain: quickBooksApi.host,
				use_server_password: true,
				app_name: 'quickbooks'
			};
			const payload = {
				method: '',
				rest_url: '',
				oauth_token: accessToken,
				headers: {
					oauth_token: accessToken
				}
			};
			payload.rest_url = `${quickBooksApi.add_time_entry(appId)}/${data[itemId]?.remote_integratable_id}`;
			payload.method = API_METHOD_TYPES.get;
			const { text = '' } = yield this.nativeAppService.proxyRequest(options, payload);
			const timeActivity = JSON.parse(text)?.TimeActivity ?? null;

			if (operationType === TIME_ENTRY_ACTIONS.toggle) {
				if (timeActivity) {
					const time = timeSheet.timeSpent.split(':')
					timeActivity.Hours = time[0];
					timeActivity.Minutes = time[1];
					payload.body = JSON.stringify(timeActivity);
					payload.rest_url = `${quickBooksApi.add_time_entry(appId)}`;
					payload.method = API_METHOD_TYPES.post;
				}
			}
			else {
				payload.rest_url = `${quickBooksApi.add_time_entry(appId)}?operation=${TIME_ENTRY_ACTIONS.delete}`;
				payload.method = API_METHOD_TYPES.post;
				const requestBody = {
					"SyncToken": timeActivity.SyncToken,
					"Id": data[itemId]?.remote_integratable_id
				};
				payload.body = JSON.stringify(requestBody);

			}

			return yield this.nativeAppService.proxyRequest(options, payload);
		}
	})) handleQuickBooks;

	@(task(function* (...params) {
		const [ticket, timeSheet, operationType, moduleId] = params;

		const { 'app_info': appInfo } = yield this.loadWidgetData.perform('workflow_max', ticket, moduleId);
		const data = appInfo?.integrated_resources ?? [];
		const itemId = this.getItemId(data, timeSheet);

		if (itemId >= 0) {
			const id = data[itemId].remote_integratable_id
			const options = {
				domain: workFlowApi.host,
				use_server_password: true,
				app_name: 'workflow_max'
			};
			const payload = {
				method: '',
				rest_url: '',
			};
			payload.body = '';

			if (operationType === TIME_ENTRY_ACTIONS.toggle) {
				payload.rest_url = `${workFlowApi.time_entry_get}/${id}`;
				payload.method = API_METHOD_TYPES.get;
				const { text = '' } = yield this.nativeAppService.proxyRequest(options, payload);
				const { Response } = JSON.parse(text);
				payload.body = UPDATE_TIME_ENTRY_PAYLOAD(Response.Time, timeSheet, this.moment, appInfo);
				payload.method = API_METHOD_TYPES.put;
				payload.rest_url = workFlowApi.time_entry_update;
			}
			else {
				payload.rest_url = `${workFlowApi.time_entry_delete}/${id}`;
				payload.method = API_METHOD_TYPES.delete;
			}

			return yield this.nativeAppService.proxyRequest(options, payload);
		}
	})) handleWorkFlowMax;
	
	@(task(function* (...params) {
		const [ticket, timeSheet, operationType, moduleId] = params;
		
		const { 'app_info': appInfo } = yield this.loadWidgetData.perform('harvest', ticket, moduleId);
		const data = appInfo?.integrated_resources ?? [];
		const itemId = this.getItemId(data, timeSheet);

		if (itemId >= 0) {
			const id = data[itemId].remote_integratable_id;

			const options = {
				domain: appInfo?.configs?.domain,
				use_server_password: true,
				app_name: 'harvest'
			};
			const payload = {
				method: '',
				rest_url: '',
			};
			payload.body = '';

			if (operationType === TIME_ENTRY_ACTIONS.toggle) {
				let timeValue = TimeUtil.getDecimalTimeFromTimeString(timeSheet?.timeSpent || timeSheet?.time_spent || 0);
				const bodyJson = {
					"hours": timeValue,
					"billable": timeSheet.billable,
					"notes": `${appInfo?.configs?.harvest_note ?? ''} ${timeSheet?.note ?? ''}`,
					"spent_at": this.moment.moment(timeSheet.executedAt).format('YYYY/MM/DD'),
				};
				payload.rest_url = this.intl.formatMessage(harvestApi.updateTimeEntry.rest_url, { remoteId: id });
				payload.method = API_METHOD_TYPES.post;
				payload.body = JSON.stringify(bodyJson);
			}
			else {
				payload.rest_url = this.intl.formatMessage(harvestApi.deleteTimeEntry.rest_url, { remoteId: id });
				payload.method = API_METHOD_TYPES.delete;
			}

			return yield this.nativeAppService.proxyRequest(options, payload);
		}
	})) handleHarvest;

	getItemId(list = [], timeSheet = {}) {
		return list.findIndex(({ local_integratable_id }) => local_integratable_id === parseInt(timeSheet.id));
	}

	handleToggleAndDelete(...params) {
		try {
			// isListAppsFetched is called before this is loaded. Hence using isAppInstalled directly
			if(this.nativeAppService.isAppInstalled('harvest')) this.handleHarvest.perform(...params);
			if(this.nativeAppService.isAppInstalled('freshbooks')) this.handleFreshBooks.perform(...params);
			if(this.nativeAppService.isAppInstalled('quickbooks')) this.handleQuickBooks.perform(...params);
			if(this.nativeAppService.isAppInstalled('workflowmax')) this.handleWorkFlowMax.perform(...params);
		}
		catch (e) {
			this.flashMessages.danger(e.toString());
		}
	}
}