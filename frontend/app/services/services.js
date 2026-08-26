import Service, { inject as service } from '@ember/service';

import { tracked } from '@glimmer/tracking';
import { isEmpty } from '@ember/utils';
import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { storageFor } from 'ember-local-storage';
import { HTTP_STATUS_CODES } from 'freshservice/constants/http-status-codes';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { MODULE_CONFIG } from 'freshservice/constants/services/module-config';
import { SERVICE_VIEW_DEFAULT, SERVICE_LIST_VIEWS } from 'freshservice/constants/services/view-config';
import { jsonStringify } from 'freshservice/utils/common';

import { SERVICE_TYPE_REF_ID, REQUEST_URLS, AMS_RELATED_SERVICES_QUERY_PARAM } from 'freshservice/constants/services/common';

// Currently holds all localStorage related manipulations
export default class ServicesService extends Service {
	@service currentUser;
	@service currentAccount;
	@service store;
	@service intl;
	@service fetch;
	@service flashMessages;
	@service router;

	// Services module storages
	@storageFor('sessions/services') servicesSessionStorage;

	// common component storages
	@storageFor('sessions/module-view') moduleViewSessionStorage;
	@storageFor('module-view/table-customization') moduleViewCustomizedColumns;
	@storageFor('module-view/view-preference') moduleViewViewPreference;

	@storageFor(MODULE_CONFIG.interfacePrefCacheKey) interfacePrefCache; // "services/list/interface"

	/**
	 * Page params preference key, getter/setter
	 */
	pageParamsPrefKey = `pageParams::${this.currentAccount.id}::${this.currentUser.userId}`;
	isServiceTypesLoaded = false;

	/**
 * viewQueryForm preference key, getter/setter
 */
	viewQueryFormKey = `servicesListViewQueryFormExpanded::${this.currentAccount.id}::${this.currentUser.userId}`;
	amsNotEnabledBannerKey = `servicesShowAmsNotEnabledBanner::${this.currentAccount.id}::${this.currentUser.userId}::${this.currentAccount.currentWorkspaceId || ''}`;
	mtoolExistingMapInfoBannerKey = `servicesMapExistingMtoolInfoBanner::${this.currentAccount.id}::${this.currentUser.userId}::${this.currentAccount.currentWorkspaceId || ''}`;

	@tracked isViewsLoaded = false;
	@tracked isViewLoading = false;
	@tracked healthFieldOptions = null;

	get viewQueryFormPref() {
		return this.getFromStorage(window.localStorage, this.viewQueryFormKey, false, 'getItem');
	}

	set viewQueryFormPref(_value) {
		const value = jsonStringify(_value);

		window.localStorage.setItem(this.viewQueryFormKey, value);
	}

	get mtoolExistingMapInfoBannerState() {
		return this.getFromStorage(window.localStorage, this.mtoolExistingMapInfoBannerKey, true, 'getItem');
	}

	set mtoolExistingMapInfoBannerState(_value) {
		const value = jsonStringify(_value);
		window.localStorage.setItem(this.mtoolExistingMapInfoBannerKey, value);
	}

	get hasServiceAwarenessFeature() {
		return this.currentAccount.hasFeature('service_awareness')
	}

	get pageParamsPref() {
		return this.interfacePrefCache.get(this.pageParamsPrefKey);
	}

	set pageParamsPref(value) {
		this.interfacePrefCache.set(this.pageParamsPrefKey, value);
	}

	constructor() {
		super(...arguments);
		this.loadAllViews();
	}

	showFailureToast() {
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
	}

	clearPageParams() {
		this.interfacePrefCache.clear(this.pageParamsPrefKey);
		return true;
	}

	canManageAsset(workspaceId) {
		return this.currentUser.hasAbility('manage_ci', workspaceId);
	}

	canViewAsset(workspaceId) {
		return this.currentUser.hasAbility('view_ci', workspaceId);
	}

	canScopeManageAsset(model) {
		return this.currentUser.hasScopedAbilities(['manage_ci'], model);
	}

	canScopeDeleteAsset(model) {
		return this.currentUser.hasScopedAbilities(['delete_ci'], model);
	}

	// from SS
	get viewQueryHash() {
		return this.getFromStorage(this.moduleViewSessionStorage, MODULE_CONFIG.queryHashKey, null);
	}

	set viewQueryHash(_value) {
		this.moduleViewSessionStorage.set(MODULE_CONFIG.queryHashKey, _value);
	}

	/**
	 * viewQueryHash preference key, getter/setter
	 */
	clearViewQueryHash() {
		this.moduleViewSessionStorage.removeItem(MODULE_CONFIG.queryHashKey);
	}

	clearViewSelected() {
		this.servicesSessionStorage.removeItem(MODULE_CONFIG.selectedViewIdKey);
		window.localStorage.removeItem(MODULE_CONFIG.selectedViewIdKey);
	}

	// from LS
	get viewSelectedFromStorage() {
		return this.getFromStorage(window.localStorage, MODULE_CONFIG.selectedViewIdKey, undefined, 'getItem');
	}

	// from SS
	get viewSelected() {
		return this.getFromStorage(this.servicesSessionStorage, MODULE_CONFIG.selectedViewIdKey, undefined);
	}

	set viewSelected(_value) {
		const value = jsonStringify({ [MODULE_CONFIG.viewIdKey]: _value });

		this.servicesSessionStorage.set(MODULE_CONFIG.selectedViewIdKey, value);
		window.localStorage.setItem(MODULE_CONFIG.selectedViewIdKey, value);
	}

	/**
	 * Get all Asset type of Service
	 * return Array: Model
	 */

	@(task(function* (reload=false) {
		let assetTypes = null;
		let assetTypeService = null;
		if (this.isServiceTypesLoaded && !reload) {
			assetTypes = yield this.store.peekAll('asset-type');
			assetTypeService = assetTypes.findBy('assetTypeRefId', SERVICE_TYPE_REF_ID);
		} else {
			assetTypes = yield this.store.query('asset-type', {asset_type_ref_id: SERVICE_TYPE_REF_ID}).catch(this.showFailureToast.bind(this));
			assetTypeService = assetTypes.findBy('parentAssetTypeId', null);
			assetTypeService.assetTypeRefId = SERVICE_TYPE_REF_ID;
		}

		this.isServiceTypesLoaded = true;

		const serviceTypeIds = [assetTypeService.id]
		const serviceTypes = assetTypes.filter(({ id, parentAssetTypeId }) => {
			const isServiceType = serviceTypeIds.includes(parentAssetTypeId)
			if (isServiceType) {
				serviceTypeIds.push(id);
			}
			return isServiceType;
		});
		return [assetTypeService, ...serviceTypes.toArray()];
	}).enqueue()) getServiceTypes;

	/**
	 * Get all fields of Asset Type. In default it will return field of asset type Service.
	 * return fields with header
	 */
	@(task(function* (id) {
		let serviceAsset = null;
		if (!id) {
			serviceAsset = yield this.getServiceAsset.perform();
		}
		const serviceFormFields = yield this.store.query('asset-type-field', {
			asset_type_id: id || serviceAsset.id
		}).catch(this.showFailureToast.bind(this));

		return serviceFormFields;
	}).enqueue()) getServiceTypeFields;

	@(task(function* () {
		if(!this.healthFieldOptions) {
			const serviceAsset = yield this.getServiceAsset.perform();
			const assetTypeFields = this.store.peekAll('asset-type-field');
			const assetTypeField = assetTypeFields.find(assetTypeField => assetTypeField.fields[0]?.asset_type_id?.toString() === serviceAsset.id);
			this.healthFieldOptions = assetTypeField?.fields.find((field) => field.name === `health_${serviceAsset.id}`).choices;
		}
		return this.healthFieldOptions;
	}).enqueue()) getHealthFieldOptions;

	/**
	 * @public
	 * @method getAssetCandidates
	 * @description EC Task for fetching asset candidates list
	 * @returns { Model<asset-candidate> }
	 */
	 @task(function* (params) {
		const assetCandidates = yield this.store.query('asset-candidate', params, { reload: true })
			.catch(() => A([]))
		return assetCandidates;
	}).enqueue() getAssetCandidates;

	/**
	 * Get Asset type service
	 * return service: Model
	 */
	@(task(function* (reload=false) {
		const allServiceType = yield this.getServiceTypes.perform(reload);
		return allServiceType.find(({ parentAssetTypeId }) => !parentAssetTypeId);
	}).enqueue()) getServiceAsset;

	getStorageCustomizedColumns() {
		return this.moduleViewCustomizedColumns.get(`${MODULE_CONFIG.module}::${this.currentAccount.id}::${this.currentUser.userId}`)
	}

	getStorageViewPreference() {
		return this.moduleViewViewPreference.get(`${MODULE_CONFIG.module}::${this.currentAccount.id}::${this.currentUser.userId}`)
	}

	getFromStorage(storage, key, errorValue, method='get') {
		let temp = storage[method](key);
		if(!isEmpty(temp)) {
			try {
				temp = JSON.parse(temp);
			} catch {
				temp = errorValue;
			}
		}
		return temp;
	}

	getViewModel(viewId = SERVICE_VIEW_DEFAULT){
		let viewModel = this.store.peekRecord('services-filter', viewId);
		if(!viewModel) {
			const viewConf = SERVICE_LIST_VIEWS[viewId];
			viewModel  = this.store.createRecord('services-filter', viewConf);
		}
		viewModel.queryHash = this.viewQueryHash;
		return viewModel;
	}

	getAllViews() {
		return this.store.peekAll('services-filter');
	}

	getActiveViewModel() {
		const view = this.viewSelected?.view || 'all';
		return this.store.peekRecord('services-filter', view);
	}

	loadAllViews() {
		if(!this.isViewsLoaded) {
			let key = null;
			for (key in SERVICE_LIST_VIEWS) {
				this.store.peekRecord('services-filter', key) || this.store.createRecord('services-filter', SERVICE_LIST_VIEWS[key]);
			}
			this.isViewsLoaded = true;
		}
	}

	@(task(function* (id) {
		let handleError = (e) => {
			if (e.errors && e.errors[0].status == HTTP_STATUS_CODES.InternalServerError) {
				this.flashMessages.danger(
					this.intl.t('fs.errors.service_unavailable', { timeout: 20 * 1000 })
				);
			} else if (e.errors && (e.errors[0].status == HTTP_STATUS_CODES.NotFound
															|| e.errors[0].status == HTTP_STATUS_CODES.Forbidden)) {
				this.flashMessages.danger(
					this.intl.t('fs.errors.generic_error'), { timeout: 10 * 1000 }
				);
				this.router.transitionTo(EMBER_ROUTES.services.view.index.name);
			} else {
				this.showFailureToast();
			}
			return {};
		};

		return yield this.store.findRecord("service", id, { reload: true, include: 'type_fields' }).catch(handleError);
	}).enqueue()) getServiceDetails;

	/**
	 * @param {Array} ids: Array of service ids / alert ids / integration ids
	 * @param {Object} extraParams: Object of extra query params to be passed in the request
	 *
	 * @return: (Promise) Array of services or business service details (if D42 enabled)
	 */
	@(task(function* (ids, extraParams = {}) {
		if(!ids.length) {
			return [];
		}

		const forList = extraParams.forList || 'services';
		const queryParam = AMS_RELATED_SERVICES_QUERY_PARAM[forList];

		if (extraParams.forList) {
			delete extraParams.forList;
		}

		// Step 1: Fetch initial services (either full objects or IDs only if D42 enabled)
		const initialResponse = yield this.store.query('service', {
			[queryParam]: ids.toString(),
			...extraParams
		}, {reload: true});

		// If D42 is enabled, the response contains only IDs. Fetch actual business service details.
		if (this.currentAccount.isD42Enabled && Array.isArray(initialResponse)) {
			const businessServiceIds = initialResponse.join(',');
			return yield this.getD42BusinessServiceDetails.perform(businessServiceIds);
		}

		return initialResponse;
	}).enqueue()) getServiceWithIds;

	/**
	 * Fetch business service details from D42 API
	 * @param {String} businessServiceIds: Comma-separated IDs (e.g., "101,103,104,105")
	 * @return: (Promise) Array of business service objects
	 */
	@(task(function* (businessServiceIds) {
		if (!businessServiceIds) {
			return [];
		}

		try {

			const url = `/api/_/itam/internal/config-items?businessapps=${businessServiceIds}`;
			const rawResponse = yield fetch(url);
			if (!rawResponse.ok) {
				throw new Error(`Business service fetch failed with ${rawResponse.status}`);
			}
			const response = yield rawResponse.json();

			// Transform D42 response format to match service model expectations
			const transformedData = this.transformD42Response(response);
			
			// Create records directly from transformed data
			const records = transformedData.map(serviceData => {
				// Check if record already exists
				let record = this.store.peekRecord('service', serviceData.id);
				if (!record) {
					record = this.store.createRecord('service', serviceData);
				} else {
					// Update existing record
					Object.assign(record, serviceData);
				}
				return record;
			});
			return records;
		} catch (error) {
			console.error('D42 Business Service Error:', error);
			this.showFailureToast();
			return [];
		}
	}).enqueue()) getD42BusinessServiceDetails;

	transformD42Response(d42Response) {
		if (!Array.isArray(d42Response?.businessapps) || !d42Response.businessapps.length) {
			return [];
		}


		const data = d42Response.businessapps.map(entry => {
			const businessappId = entry.businessapp_id.toString();
			
			
			return {
				...entry,
				id: businessappId,
				displayId: businessappId,
				applicationType: entry.app_type,
				containsPii: entry.is_contains_pii,
				isInternetAccessible: entry.is_internet_accessible,
				migrationGroup: entry.migration_group,
				serviceLevel: entry.service_level,
				workspaceId: entry.workspace_id,
				groupId: entry.group_id,
				agentId: entry.agent_id,
			};
		});


		return data;
	}

	async bulkRestore(restoreIds, onSuccess, onError, onFinally = () => { }) {

		if (restoreIds?.length) {
			const requestURL = this.intl.formatMessage(REQUEST_URLS.bulk_restore, { ids: restoreIds.toString() });
			await this.fetch.request(requestURL, { method: 'PUT' }).then((response) => {
				this.flashMessages.success(
					this.intl.t('fs.services.status_texts.restore_success_many', {
						count: restoreIds.length
					})
				);
				onSuccess?.(response);
			}).catch((err) => {
				this.showFailureToast();
				onError?.(err);
			}).finally(onFinally);
		}
	}

	async bulkDeleteForever(deleteIds, onSuccess, onError, onFinally = () => { }) {
		if (deleteIds?.length) {
			const requestURL = this.intl.formatMessage(REQUEST_URLS.bulk_delete_forever, { ids: deleteIds.toString() });
			await this.fetch.request(requestURL, {
				method: 'DELETE',
			}).then((response) => {
				this.flashMessages.success(
					this.intl.t('fs.services.status_texts.delete_forever_success_many', {
						count: response.success_count
					})
				);
				onSuccess?.(response);
			}).catch((err) => {
				this.showFailureToast();
				onError?.(err);
			}).finally(onFinally);
		}
	}

	async deleteRecord(service, onSuccess, onError, onFinally = () => { }) {
		if (service) {
			await this.fetch.request(`services/${service.id}`, {
				method: 'DELETE',
			}).then((response) => {
				onSuccess?.(response);
			}).catch((err) => {
				onError?.(err);
			}).finally(onFinally);
		}
	}

	async restore(service, onSuccess, onError, onFinally = () => { }) {
		if (service) {
			await service.restore().then((response) => {
				this.flashMessages.success(this.intl.t('fs.services.status_texts.restore_success'));
				onSuccess?.(response);
			}).catch((err) => {
				this.showFailureToast();
				onError?.(err);
			}).finally(onFinally);
		}
	}

	async deleteForever(service, onSuccess, onError, onFinally = () => { }) {
		if (service) {
			await service.deleteForever().then((response) => {
				this.flashMessages.success(this.intl.t('fs.services.status_texts.delete_forever_success'));
				onSuccess?.(response);
			}).catch((err) => {
				this.showFailureToast();
				onError?.(err);
			}).finally(onFinally);
		}
	}

}
