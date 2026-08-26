import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, set } from '@ember/object';
import { run } from '@ember/runloop';
import { task, all as taskAll } from 'ember-concurrency';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';
import { jsonStringify } from 'freshservice/utils/common';
import { tableHeadersBuilder, updateHeaderModel } from 'freshservice/utils/ember-table-utils';
import { TABLE_CONFIG, TABLE_HEADERS, TABLE_HEADER_CUSTOM } from 'freshservice/constants/services/table-config';
import { MODULE_CONFIG } from 'freshservice/constants/services/module-config';
import { SERVICE_VIEW_TRASH } from 'freshservice/constants/services/view-config';
import { COLUMN_CUSTOMIZER } from 'freshservice/constants/module-view';
import { SERVICE_TYPE_REF_ID } from 'freshservice/constants/services/common';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
import { isCustomLookupField } from 'freshservice/constants/assets/asset-filter-view';
import { getAttrForLink } from 'freshservice/utils/common';
import { GLOBAL_WORKSPACE_TEMPLATE_TYPE } from 'freshservice/constants/workspace/common';

export default class AmsServicesListComponent extends Component {

	perPage = TABLE_CONFIG.PER_PAGE;
	moduleConfig = MODULE_CONFIG; // Used in template
	module = MODULE_CONFIG.module;
	viewPreference = COLUMN_CUSTOMIZER.TABLE_VIEW_TYPES.table;
	defaultShowCustomFieldsCC = true;
	potentialLinkClass = getAttrForLink('/a/services/potential-services', 'potential-link bold');

	@service store;
	@service router;
	@service flashMessages;
	@service intl;
	@service fetch;
	@service currentAccount;
	@service currentUser;
	@service agentsGroups;
	@service('services') servicesService;
	@service('alerts') alertsService;

	@tracked tableHeader = TABLE_HEADERS(this.intl);
	@tracked hasNext = false;
	@tracked highlightedRow;
	@tracked headers = [];
	@tracked services = [];
	@tracked meta = {};
	@tracked queryParams = {};
	@tracked showCreateModel = false;
	@tracked showSidebar = this.servicesService.viewQueryFormPref || false;
	@tracked isSearchActive = false;
	@tracked searchTerm = '';
	@tracked isEnableServiceModalActive = false;
	@tracked showLoader = true;
	@tracked deleteModalActive = false;
	@tracked potentialCount = null;
	@tracked canShowBulkActionsBtn = false;

	get isModernPage() {
		return window.mode === 'modern-ui';
	}

	get isTrashView() {
		return this.selectedView.id === SERVICE_VIEW_TRASH;
	}
	get selectedView() {
		return this.servicesService.getActiveViewModel();
	}

	get preDefinedViewList() {
		return this.servicesService.getAllViews();
	}

	get canShowAlertBanner() {
		if (this.currentAccount.isD42Enabled) {
			return false;
		}
		return this.isAmsEnabled && this.potentialCount && this.services.length && !this.isSearchApplied && !this.isFilterApplied && !this.isTrashView;
	}

	get isFilterApplied() {
		return !!Object.keys(this.queryParams?.query_hash || {}).length;
	}

	get isSearchApplied() {
		return !!this.searchTerm?.length || this.isSearchActive;
	}

	get canShowSearchBox() {
		return !this.isFilterApplied && !this.isTrashView;
	}

	/**
	 * In below cases should not show the create service button
	 * - Trash
	 * - Empty state of filter
	 * - Empty state of search
	 */
	get canShowCreateService() {
		return !(this.isDataLoading || this.isTrashView || ((this.isFilterApplied || this.isSearchApplied) && !this.services.length));
	}

	/**
	 * In below cases should not show the create service button
	 * - Empty state of Trash
	 * - when search is applied
	 */
	get canShowFilterIcon() {
		return !(this.isDataLoading || this.isSearchApplied || (this.isTrashView && !this.isFilterApplied && !this.services.length));
	}

	get canPerformBulkActions() {
		// No need to show checkbox unless trash view
		return this.isTrashView;
	}

	get isFilterSupportedView() {
		return !MODULE_CONFIG.filterUnSupportedViews.includes(this.args.modelView?.id);
	}

	get enableDragDropFreezeColumns() {
		return !TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN.hidden;
	}

	get page() {
		return +this.queryParams.page || TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.page;
	}

	get sortBy() {
		return this.args.modelParams.order_by || TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_by;
	}

	get dir() {
		return this.args.modelParams.order_type || TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES.order_type;
	}

	get isInitDataLoading() {
		return this.initTask.isRunning;
	}

	get isDataLoadedAndExist() {
		return !this.isDataLoading && this.services?.length;
	}

	get isDataLoading() {
		return  this.showLoader && this.fetchModelContent.isRunning;
	}

	get hasOnlyDisplayAlertManagement() {
		return this.alertsService.hasOnlyDisplayAlertManagement;
	}

	get isAMSEnabledWs() {
		return this.currentAccount.hasWorkspaceFeature('alert_management');
	}

	get isAmsEnabled() {
		return this.alertsService.isAMSEnabled;
	}

	get amsBannerText() {
		const translatedText = this.intl.t('fs.services.enable-ams-banner.content', { alert_management: '|' }).split('|');
		return { prefix: translatedText[0], suffix: translatedText[1] };
	}

	get isNotGlobalWs() {
		const currentWs = this.store.peekRecord('workspace', this.currentAccount.currentWorkspaceId);
		return currentWs?.templateType !== GLOBAL_WORKSPACE_TEMPLATE_TYPE;
	}

	get canConfigureAms() {
		return this.alertsService.canConfigureAms(this.currentAccount.currentWorkspaceId);
	}

	get canCreateService() {
		return this.servicesService.canManageAsset();
	}

	get columns() {
		const filteredHeaders = this.headers.filter(h => h.name !== 'display_id'); // since display_id gets combined with subject column
		const CHECKBOX_COLUMN = this.canPerformBulkActions && TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN;
		return tableHeadersBuilder({
			headers: filteredHeaders,
			tableConfig: TABLE_CONFIG,
			checkboxColumn: CHECKBOX_COLUMN,
			fixedColsDragHandleColumn: TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
		});
	}

	@(task(function* (params) {
		const viewModel = this.servicesService.getActiveViewModel();
		const queryParamNew = { ...TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES, ...params, ...viewModel.params };
		// For now Backend wont accept view in query
		delete queryParamNew.view;
		this.queryParams = queryParamNew;
		const results = yield this.store.query(this.module, { ...this.queryParams }).catch((e) => {
			// If the error is not Service type disabled then show toast message
			if(!(e?.errors?.[0]?.detail?.field === 'asset_type_id' && e?.errors?.[0]?.detail?.code === 'disabled_service_asset_type')) {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
			return null;
		});
		this.services = results?.toArray() || [];
		this.meta = { count: results?.meta.total_items || 0, ...results?.meta };
		if(this.queryParams.page > 1 && this.queryParams.page > this.meta.total_pages) {
			this.args.updateIndexPage({ ...this.queryParams, page: this.meta.total_pages }, this.selectedView);
			return;
		}
		this.highlightedRow = this.services?.[0];
		this.hasNext = results?.meta?.current_page !== results?.meta?.total_pages;
		if(this.showSidebar && !this.services?.length  && !this.isFilterApplied) {
			this.toggleSidebar();
		}
		run.later(() => window.scrollTo({ top: 0, behavior: 'smooth' }), 100);
	}).restartable()) fetchModelContent;

	// Begin
	@task(function* () {
		const localView = this.servicesService.getStorageViewPreference();
		this.viewPreference = localView?.view_preference || this.viewPreference;
		this.currentUser.setPreferredTableView(this.module, this.viewPreference);
		if(this.alertsService.isAMSEnabled)	{
			this.store.query('asset-candidate', {
				only: 'count'
			}).then((result) => {
				this.potentialCount = result.meta?.count;
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			});
		}
		this.headers = yield this.fetchHeaders();
		yield taskAll([
			this.fetchModelContent.perform({ ...this.args.modelParams }),
			this.agentsGroups.taskInstance
		]);
	}) initTask;

	async loadHeaderAndContent() {
		this.headers = await this.fetchHeaders();
		await this.fetchModelContent.perform({ ...this.args.modelParams });
	}

	async fetchHeaders() {
		let { columns, frozen_columns } = this.servicesService.getStorageCustomizedColumns() || { columns: {}, frozen_columns: [] };

		if(!this.currentAccount.isMultiWorkspaceMode ) {
			this.tableHeader = this.tableHeader.filter((header) => header.id !== 'workspace_id');
		}
		if (Object.keys(columns).length === 0) {
			columns = this.tableHeader.reduce((prev, curr) => {
				if (curr.selected) prev[curr.name] = curr.position;
				return prev;
			}, {});
		}
		frozen_columns = frozen_columns || [];
		let queryHash = this.args.modelParams.query_hash;
		queryHash = (queryHash && JSON.parse(queryHash)) || [];
		const assetTypeHash = queryHash?.find?.((hash) => hash.condition === 'asset_type_id');
		let customFields = [];
		if(assetTypeHash || this.defaultShowCustomFieldsCC) {
			const serviceTypeModel =  await this.servicesService.getServiceAsset.perform();
			const lastColumnPosition = this.tableHeader.length + 1;
			let customHeaders = await this.servicesService.getServiceTypeFields.perform(assetTypeHash?.value?.[0]);
			// First two headers(0,1) having default field. On index 2 onwards custom fields starts.
			customHeaders = customHeaders?.toArray().splice(2);
			let headerIndex = 0;
			customFields = customHeaders.reduce((accFields, header) => {
				let headerFields = header.fields;
				if(headerFields[0]?.asset_type_id === +serviceTypeModel.id) {
					headerFields = header.fields?.filter((field) => {
						return field.name != `health_${serviceTypeModel.id}`;
					});
				}

				headerFields.forEach((field) => {
					const buildHeader =  (field) => ({ ...TABLE_HEADER_CUSTOM,
						id: `${field.name}`,
						name: `${field.name}`,
						position: lastColumnPosition + headerIndex++,
						label: unEscapeSpecialChars(field.label),
						key: `type_fields.${field.name}${isCustomLookupField((field)) ? '.value' : ''}`
					});
					accFields.push(buildHeader(field));
					if(field.field_type === 'nested_field') {
						field.levels.forEach((level) => {
							accFields.push(buildHeader(level));
						});
					}
				});

				return accFields;
			}, []);
		}
		const headersModel = updateHeaderModel(this.store, this.module, [...this.tableHeader, ...customFields], {...columns}, frozen_columns);
		return headersModel;
	}

	applySearch(canShowLoader = false) {
		this.showLoader = canShowLoader;
		const searchQuery = { page:1, search: (this.searchTerm || undefined) };
		let resetTypeFieldSort = null;
		if(this.queryParams?.order_by?.startsWith('typeFields.')) {
			resetTypeFieldSort = {...TABLE_CONFIG.DEFAULT_QUERY_PARAM_VALUES, ...searchQuery}
		} else {
			resetTypeFieldSort = { ...this.queryParams, ...searchQuery};
		}
		this.fetchModelContent.perform(resetTypeFieldSort).finally( () => {
			this.showLoader = !canShowLoader;
		}) ;
	}

	reloadCurrentPage() {
		this.fetchModelContent.perform({ ...this.queryParams });
	}

	@action
	didInsert(){
		this.initTask.perform()
	}

	@action
	onTableDestroy() {
		this.store.unloadAll(`${this.module}-table-header`);
	}

	@action
	onViewChange() {
		this.loadHeaderAndContent()
	}

	@action
	setPageNav({ page }) { // page: updated page number
		this.args.updateIndexPage({
			...this.queryParams,
			...this.searchTerm ? { search: this.searchTerm } : {},
			page,
		}, this.selectedView)
	}

	@action
	columnCustomizerCallback({ headers }) {
		this.headers = [...headers.toArray()];
	}

	@action
	sortPaginate({ page, dir, sortBy }) {
		const params = {
			...this.queryParams,
			page, 							// retain the same page on sort
			order_by: sortBy,
			order_type: dir,
		};
		this.args.updateIndexPage(params, this.selectedView);
	}

	@action
	async toggleCreateModel(isShow) {
		const serviceTypeModel = await this.servicesService.getServiceAsset.perform(true);
		if(serviceTypeModel.visible) {
			this.showCreateModel = isShow;
		} else {
			this.isEnableServiceModalActive = true;
		}
	}

	@action
	toggleSidebar() {
		this.showSidebar = !this.showSidebar;
		this.servicesService.viewQueryFormPref = this.showSidebar;

		// reset drag handlers when there is a toggle
		window.dispatchEvent(new Event('table-adjust'));
	}

	@action
	viewQueryFormCallback(queryHash) {
		// update queryHash in localStorage/sessionStorage
		this.queryParams.query_hash = queryHash ? jsonStringify(queryHash) : null;
		// When view is applied
		// Always reset page to 1 on query change
		this.args.updateIndexPage({ ...this.queryParams, page: 1 }, this.selectedView);
		this.servicesService.pageParamsPref = { ...this.servicesService?.pageParamsPref || {}, page: 1 };

	}

	@action
	onSearchAction() {
		this.showSidebar && this.toggleSidebar();
		this.applySearch();
	}

	@action
	onSearchInvalidLength() {
		if(!this.searchTerm) this.applySearch();
	}

	@action
	onSearchClear() {
		this.applySearch(true);
	}
	@action
	onSearchFocusOut() {
		this.isSearchActive = false;
	}

	@action
	onSearchFocusIn() {
		this.isSearchActive = true;
	}

	@action
	async onEnableServiceType() {
		const serviceTypeModel = await this.servicesService.getServiceAsset.perform();
		serviceTypeModel.rollbackAttributes();
		serviceTypeModel.visible = true;
		await serviceTypeModel.save()
			.then(() => {
				serviceTypeModel.assetTypeRefId = SERVICE_TYPE_REF_ID;
				this.isEnableServiceModalActive = false;
				this.showCreateModel = true;
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			})
			.finally(() => {
				serviceTypeModel.assetTypeRefId = SERVICE_TYPE_REF_ID;
			});
		await this.servicesService.getServiceTypes.perform(true);
	}

	resetParamsFromStorage() {
		this.servicesService.clearViewQueryHash();
		this.servicesService.clearPageParams();
		this.servicesService.clearViewSelected();
	}

	@action
	discardViewChanges() {
		this.selectedView.queryHash = null;
		this.servicesService.pageParamsPref = {};
		// transition to route from parent component, to fetch new module entity data
		this.viewQueryFormCallback(this.selectedView.queryHash)
	}

	@action
	async onViewSelect(view = null, closeMenu) {
		this.searchTerm = '';
		this.showSidebar && this.toggleSidebar();
		const viewId = view.id || MODULE_CONFIG.defaultView;
		this.servicesService.viewSelected = viewId;
		this.args?.resetViewQueryParams();
		this.resetParamsFromStorage();
		this.args.updateIndexPage({ search: undefined, page: 1 }, { id: viewId });
		closeMenu(true);
	}

	@action
	onRestore(selectedRows, resetSelectionCallback) {
		const restoreIds = selectedRows?.map((service) => +service.id) || [];
		resetSelectionCallback?.();
		this.servicesService.bulkRestore(restoreIds,() => {
			this.reloadCurrentPage();
		});
	}

	@action
	onDeleteForever(selectedRows, resetSelectionCallback) {
		const deleteIds = selectedRows?.map((service) => +service.id) || [];
		resetSelectionCallback?.();
		this.servicesService.bulkDeleteForever(deleteIds, () => {
			this.reloadCurrentPage();
		});
		this.deleteModalActive = false;
	}

	@action
	onAutoRefreshReload() {
		this.services.forEach((service) => service.isAutoUpdated && set(service, 'isAutoUpdated', false));
		const params = this.router.currentRoute.queryParams;
		// Hack to transition to or refresh the route updated by time
		const perPage = params.per_page ? undefined : this.perPage;
		// Reset filter and search. List current view by updated time order.
		this.router.transitionTo(EMBER_ROUTES.services.view.show.name, this.selectedView.id, {
			queryParams: {
				order_by: 'updated_at',
				order_type: 'desc',
				page: 1,
				per_page: perPage
			}
		});
	}

	@action
	onServiceUpdated({ needs_attention, operational }) {
		this.services.forEach((service) => {
			let rowId = service.id;
			let isAutoUpdateRow = operational?.includes(rowId) || needs_attention?.includes(rowId);
			if(isAutoUpdateRow){
				set(service, 'isAutoUpdated', isAutoUpdateRow);
			}
		});
	}

	@action
	canShowBulkActions(_ele, args) {
		const services = args[0];
		services.forEach((service) => {
			if(this.servicesService.canScopeDeleteAsset(service)) {
				this.canShowBulkActionsBtn = true;
				return;
			}
		})
	}

	@action
	clearListener(event) {
		if (event.target.id === 'service_clear_search_keywords') {
			this.searchTerm = '';
			this.onSearchClear();
		} else if (event.target.id === 'service_reset_filter') {
			this.discardViewChanges();
		}
	}

}
