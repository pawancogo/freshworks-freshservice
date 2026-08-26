import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { run } from '@ember/runloop';
import { getOwner } from '@ember/application';
import { action, computed, set } from '@ember/object';
import { isEmpty, isPresent } from '@ember/utils';
import { inject as service } from '@ember/service';

import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { underscore } from '@ember/string';
import { equal } from 'macro-decorators';

import AllyUtils from 'freshservice/utils/ally-utils';
import FieldUtils from 'freshservice/utils/field-utils';
import { getCustomDateFields, moduleListPageFeatures } from 'freshservice/utils/module-view';
import { tableHeadersBuilder, sortableColumnsArrayBuilder, extractHeaderIncludes } from 'freshservice/utils/ember-table-utils';
import { navigateToModuleDetails, hookDynamicBannerBasedCalc, jsonStringify, appendAddnKeyBasedOnFlag, getEnvValue } from 'freshservice/utils/common';
import { transformHeaderToAPIFormat } from 'freshservice/utils/tcpr/common';

import { PCR_EXPORT_LEARN_MORE_LINK } from 'freshservice/constants/support-article-urls';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { EMPLOYEE_JOURNEY_MODULES, LOAD_SAMPLE_DATA_MAX_RETRY_COUNT } from 'freshservice/constants/module-view';
import { ADV_FILTER_ENHANCEMENT_FIELDS_BY_MODULE } from 'freshservice/constants/common/export_module_fields';
import { TABLE_CONFIG } from 'freshservice/constants/module-table';
import {
	ADJACENT_ITEMS_UNSUPPORTED_VIEWS,
	ADJACENT_ITEMS_SUPPORTED_MODULES
} from 'freshservice/constants/app-components/adjacent-items';
import { assert } from '@ember/debug';

const GENERIC_ERROR = 'fs.errors.something_went_wrong';
const DEFAULT_UNSUPPORTED_EXPORT_VIEWS = ['deleted'];
const DEFAULT_BANNER_VIEWS = ['deleted'];
const DEFAULT_VIEWS_WITH_PADDING = ['deleted'];

/**
 * @class TCPRListComponent
 * @description
 *  - This is the base class for all the PCR List components.
 *  - Currently used in Problems and Changes list page. To be used in Release list page.
 *  - Not used in Tickets list.
 *  - Contains all the common logics required for the list component and attrs attached in the template file.
 *  - Common logics include - handling headers, model content, count, kb shortcuts, row click callbacks, filter toggle, etc
 * @public
 */
// Should this be renamed to ModuleListComponent ?? so that any module can use it, with standard table list page
export default class TCPRListComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service router;
	@service moment;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service columnCustomizer;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	@service cookies;
	@service('keyboard-shortcuts.tpcr-list') tpcrListShortcutsService;

	@tracked count = 0;
	@tracked model = null;
	@tracked headers = []; // contains 'display_id' header also, though not rendered in table.
	@tracked selectedRows;
	@tracked highlightedRow;
	@tracked hasNext = false;
	@tracked filtersListLoaded = false;
	@tracked headerIncludes = '';
	@tracked showSidebar = this.moduleService.viewQueryFormPref ?? (!JSON.parse(this.cookies.read(`${this.module}-filter-closed`) || null) ?? true)
	@tracked bulkActionsFailedEntityModal = false;
	@tracked exportModalActive = false;
	@tracked permissions = null;
	@tracked viewQueryFormPref;
	@tracked isSearchServiceDown = false;
	@tracked retryFetchModelCount = 0;

	// this variables used for `tcpr-common/delete` component which works on actionType (eg, `delete`, `restore`, `deleteForever`, `emptyTrash`) for single and bulk both
	@tracked deleteComponentActionType;
	// this variable will be true for all the `tcpr-common/delete` component related functionality
	@tracked isDeleteLikeAction;
	// this variable used to show confirmation modal for `tcpr-common/delete` component related functionality
	@tracked showDeleteConfirmation;
	@tracked actualTotalRecordCount = 0;

	@equal('args.modelParams.view', 'deleted') isTrashFilter;
	@equal('args.modelParams.view', 'monitored_by') isWatchFilter;  // 'Entities I'm Watching'

	module = null;
	tableConfig = null;
	moduleConfig = null;
	modulePlural = null;
	moduleService = null;
	moduleAutoRefreshService = null;
	moduleFieldAPICallInstance = null;
	bulkAssignAgentKey = 'ownerId';
	childReferences = {};
	moveFocusToTableAfterDataLoad = false;
	defaultSortColumns = [];
	associationEntitiesFormFields = {};
	totalRecordLimit = TABLE_CONFIG.TOTAL_RECORD_LIMIT;
	fallbackDbModel = null;

	viewList = {
		burgerMenuCustomClass: 'module-view-list',
		menuTriggerCustomClass: 'module-view-list-trigger'
	};

	get translatedModuleNamePlural() {
		return this.intl.moduleName(this.moduleConfig.module, { plural: true });
	}

	get pageLimitExceededMessage() {
		return this.intl.t(`fs.errors.${this.moduleConfig.module}_page_limit_exceeded`);
	}

	get exportLearnMoreLink() {
		return this.hasEntityExportEnhancements ? PCR_EXPORT_LEARN_MORE_LINK[this.moduleConfig.module] : '';
	}

	get viewActions() {
		return {
			permissions: {
				visibleToOptions: this.viewVisibleToOptions,
				canCreateAndUpdateView: this.permissions?.canCreateAndUpdateView || EMPLOYEE_JOURNEY_MODULES.includes(this.module),
				canShareView: this.permissions?.canShareView,
        canManageView: this.permissions?.canManageView
			}
		};
	}

	get sortParams() {
		return this.tableConfig?.SORT_PARAMS(this.intl);
	}

	get rowGreyOutConditions() {
		return this.tableConfig?.ROW_GREY_OUT_CONDITIONS;
	}

	get enableDragDropFreezeColumns() {
		return !this.tableConfig?.FIXED_COLS_DRAG_HANDLE_COLUMN?.hidden;
	}

	get moveableWorkspaces() {
		// same condition goes for all `PCR` modules
		return this.currentUser.getPrivilegedWorkspaces(`create_${this.modulePlural}`);
	}

	get isMoveDisabled() {
		return this.moveableWorkspaces.length <= 1 || !this.currentUser.hasAbility(`move_${this.modulePlural}`);
	}

	// Used to decide when to show bulk actions toolbar, render selectAll checkbox, row checkboxes
	get canPerformBulkActions() {
		if(this.moduleConfig.restrictBulkActions) return false;

		return this.permissions?.canPerformBulkAction || (this.permissions?.canView && this.isWatcherFilter);
	}

	get canViewOnly() {
		return this.permissions?.canView && !this.permissions?.canPerformBulkAction;
	}

	get canApplyShortcutOnRow() {
		return this.highlightedRow;
	}

	// FOR TASKS ON PAGE LOAD & INITIAL SHIMMER
	get isInitDataLoading() {
		return this.initTask.isRunning || !!this.shouldRetryFetch;
	}

	// FOR FADE LOADER, NO MORE SHIMMERS AFTER INITIAL LOAD
	get isDataLoading() {
		return this.fetchModelContent.isRunning || this.fetchHeaders.isRunning;
	}

	get shouldRetryFetch() {
		return this.hasSearchPlatformEnhancements && this.model?.length === 0 && !!this.args?.sampleDataSeeded && this.retryFetchModelCount < LOAD_SAMPLE_DATA_MAX_RETRY_COUNT;
	}

	get isAgentsGroupsFetchPending() {
		return this.agentsGroupsService.isRunning;
	}

	get isModuleFieldsFetchPending() {
		return this.moduleFieldAPICallInstance?.isRunning;
	}

 	get pageParams() {
		return this.moduleService?.pageParamsPref || {};
	}

	get hasEntityExportEnhancements() {
		return true;
	}

	get isTotalRecordLimitExceeded() {
		return this.hasSearchPlatformEnhancements && this.actualTotalRecordCount > this.totalRecordLimit;
	}

	get showRestrictedLimitBanner() {
		const totalRecords = this.meta?.count || 0;
		const totalPages = Math.ceil(totalRecords / this.perPage);

		return !this.isTrashFilter && (this.isTotalRecordLimitExceeded && this.page === totalPages);
	}

	@computed('args.modelParams.page')
	get page() {
		return +this.pageParams?.page || 1;
	}

	get perPage() {
		if (this.hasSearchPlatformEnhancements && !this.isSearchServiceDown) {
			return +this.pageParams?.per_page || this.currentUser.perPageCount || this.tableConfig.PER_PAGE;
		}
		return this.tableConfig.PER_PAGE;
	}

	@computed('args.modelParams.order_by')
	get sortBy() {
		return this.pageParams?.order_by || this.args.modelView?.orderBy;
	}

	@computed('args.modelParams.order_type')
	get dir() {
		return this.pageParams?.order_type || this.args.modelView?.orderType;
	}

	get queryHashForFilterIndex() {
		if (isEmpty(this.moduleService?.viewQueryHash)) return null;
		return jsonStringify(this.moduleService?.viewQueryHash);
	}

	get advancedQueryHashForFilterIndex() {
		if(isEmpty(this.moduleService?.viewAdvancedQueryHash)) return null;
		return jsonStringify(this.moduleService?.viewAdvancedQueryHash);
	}

	get showExportButton() {
		if(this.moduleConfig.restrictExport) return false;

		const exportUnsupportedViews = isPresent(this.options.exportUnsupportedViews) ? this.options.exportUnsupportedViews : DEFAULT_UNSUPPORTED_EXPORT_VIEWS;
		const currentView = this.args.modelParams.view;

		return this.model?.length && !exportUnsupportedViews.includes(currentView) && !this.isSearchServiceDown;
	}

	// `@computed` is necessary tp invoke auto-width extender and auto-fixer logics
	// in ember - table - utils dynamically to handle table with/without filter right pane use cases
	@computed('headers', 'viewQueryFormPref', 'args.modelParams.view', 'initTask.isRunning')
	get columns() {
		if (isEmpty(this.headers)) {
			return [];
		}

		let filteredHeaders = this.headers.filter(h => h.name !== 'display_id'); // since display_id gets combined with subject column
		const CHECKBOX_COLUMN = this.canPerformBulkActions && this.tableConfig.DEFAULT_CHECKBOX_COLUMN;

		let tableHeaders =  tableHeadersBuilder({
			headers: filteredHeaders,
			tableConfig: this.tableConfig,
			checkboxColumn: CHECKBOX_COLUMN,
			fixedColsDragHandleColumn: this.tableConfig.FIXED_COLS_DRAG_HANDLE_COLUMN,
			service: this.moduleService
		});

		if(this.hasSearchPlatformEnhancements && this.isSearchServiceDown) { //Disable all column sorting for search down time scenario
			tableHeaders.forEach(column => set(column, 'isSortable', false));
		}

		return tableHeaders;
	}

	get sortableColumns() {
		if (isEmpty(this.headers)) {
			return {};
		}

		if(!this.hasSearchPlatformEnhancements)	return [];//Don't compute sortableColumns if sort/filter enhancement is not enabled

		const sortableHeaders = sortableColumnsArrayBuilder({
			headers: this.headers,
			tableConfig: this.tableConfig
		});

		return sortableHeaders;
	}

	get meta() {
		return this.count > 0 ? { count: this.count } : {};
	}

	get queryParams() {
		let params = {
			page: this.page,
			per_page: this.perPage,
			order_by: this.sortBy,
			order_type: this.dir,
			query_hash: this.queryHashForFilterIndex,
			[this.moduleConfig.apiViewIdKey]: this.args.modelView?.id || this.moduleConfig.defaultView,
		};

		if(this.hasAdvancedFiltersFeature) {
			params.advanced_query_hash = this.advancedQueryHashForFilterIndex;
		}

		if (isPresent(this.headerIncludes)) {
			params.include = this.headerIncludes;
		}

		if (this.isWorkspaceApplicable) {
			params.workspace_id = this.workspaceId;
		}

		return params;
	}

	get isFilterSupportedView() {
		let unSupportedViews = this.moduleConfig?.filterUnSupportedViews
		return !unSupportedViews.includes(this.args.modelView?.id);
	}

	get currentViewEntityIds() {
		return this.model?.map(({id}) => id);
	}

	get allSelectedHeaders() {
		const flatten = (res, header) => {
			header.selected && res.push(header);
			if (isPresent(header.nested)) {
				const mapper = (nested) => {
					if (nested.selected) {
						return { ...nested, default: header.default, isNestedChildField: true };
					}
				};
				const nestedArr = header.nested.map(mapper).filter(Boolean);
				res.push(...nestedArr);
			}
			return res;
		};

		return this.headers.reduce(flatten, []);
	}

	get enableBanner() {
		const bannerViews = isPresent(this.options?.bannerSupportedViews) ? this.options.bannerSupportedViews : DEFAULT_BANNER_VIEWS;
		return bannerViews.includes(this.args.modelView?.id) || this.isSearchServiceDown || this.showRestrictedLimitBanner;
	}

	get warningInfoBanner() {
		if(this.isSearchServiceDown) return this.intl.t('fs.errors.search_service_down_banner');
		if(this.isTrashFilter) return this.intl.t(`fs.${this.modulePlural}.trash_banner`);
		if(this.showRestrictedLimitBanner) return this.pageLimitExceededMessage;
		return null;
	}

	get isTablePaddingRequired() {
		const paddingReqdViews = isPresent(this.options?.tablePaddingRequiredViews) ? this.options.tablePaddingRequiredViews : DEFAULT_VIEWS_WITH_PADDING;
		return paddingReqdViews.includes(this.args.modelView?.id) || this.isSearchServiceDown;
	}

	get isWorkspaceApplicable() {
		return this.currentAccount.isMultiWorkspaceMode && !this.moduleConfig.workspaceNotApplicable;
	}

	@computed('args.modelView')
	get workspaceId(){
		if(this.isWorkspaceApplicable) {
			if(this.args.modelView?.advancedQueryHash) {
				return +this.args.modelView?.advancedQueryHash?.all?.find(obj => obj.condition === 'workspace_id')?.value;
			}
			return +this.args.modelView?.queryHash?.find(obj => obj['condition'] === 'workspace_id')?.value || GLOBAL_WORKSPACE_DISPLAY_ID;
		}
		return null;
	}

	// should support unwatch icon for custom filters creater on top of `Entities` I'm watching
	get isWatcherFilter() {
		let hasWatcherInFilter = false;
		if(this.hasAdvancedFiltersFeature && this.args.modelView?.advancedQueryHash) {
			hasWatcherInFilter = !!this.args.modelView?.advancedQueryHash?.all?.some(obj => obj.condition === 'watcher_ids');
		}
		else {
			hasWatcherInFilter = !!this.args.modelView?.queryHash?.some(query => query.condition === 'watcher_ids');
		}

		return this.isWatchFilter || hasWatcherInFilter;
	}

	get elementToFocusAfterTableRefresh() {
		//Take the focus to the table after the table content is refreshed
		return (this.model.length > 0) ? '.column-customizer-btn' : '#default-state-container a';
	}

	get hasSearchPlatformEnhancements() {
		return this.moduleListPageFeatures?.hasSearchPlatformSupport;
	}

	get moduleListPageFeatures() {
		return moduleListPageFeatures(this.moduleConfig.module, this.currentAccount);
	}

	get tableSortType() {
		return (this.hasSearchPlatformEnhancements && this.sortableColumns.length) ? 'header-dropdown' : 'dropdown';
	}

	get canUpdatePerPage() {
		return this.hasSearchPlatformEnhancements && !this.isSearchServiceDown;
	}

	get showFiltersSection() {
		return this.showSidebar && this.isFilterSupportedView && !this.isSearchServiceDown;
	}

	get showFilterToggleBtn() {
		return !this.isInitDataLoading && this.isFilterSupportedView && !this.isSearchServiceDown;
	}

	get filterDependenciesLoaded() {
		return !this.moduleService.isViewLoading &&
		!this.isAgentsGroupsFetchPending &&
		!this.isModuleFieldsFetchPending &&
		!this.isAssociationEntitiesFieldsFetchPending;
	}

	get isAssociationEntitiesFieldsFetchPending() {
		return this.hasAdvancedFiltersFeature && this.fetchAssociationEntitiesFormFields.isRunning;
	}

	get hasAdvancedFiltersFeature() {
		return this.hasSearchPlatformEnhancements && this.moduleListPageFeatures.hasAdvancedFiltersFeature;
	}

	get hasSearchPlatformFallbackSupport() {
		return this.moduleListPageFeatures.hasSearchPlatformFallbackSupport;
	}

	get deleteForeverSuccessKey() {
		return appendAddnKeyBasedOnFlag(`fs.${this.modulePlural}.errors.delete_forever_success`, this.hasSearchPlatformEnhancements, '_shortly');
	}

	get moveWorkSpaceSuccessMsg() {
		return appendAddnKeyBasedOnFlag(`fs.${this.modulePlural}.move_workspace.success_msg`, this.hasSearchPlatformEnhancements, '_shortly');
	}

	get exportAdditionalFields() {
		let additionalFields = [];

		if(this.hasSearchPlatformEnhancements) additionalFields = [...ADV_FILTER_ENHANCEMENT_FIELDS_BY_MODULE(this.intl, this.module, this.currentAccount)];

		return additionalFields;
	}

	constructor(opts, ...args) {
		// Assert mandatory params
		assert(
			'moduleConfig data is required to load TCPR list component',
			isPresent(opts.moduleConfig)
		);

		assert(
			'tableConfig data is required to load TCPR component',
			isPresent(opts.tableConfig)
		);

		assert(
			'options data is required to load TCPR component',
			isPresent(opts.options)
		);

		super(...args);

		if (isPresent(opts)) {
			this.setPropsAndInit(opts);
		}
	}

	/**
	 * @method setParentPropsAndInit
	 * @param {Object} opts
	 * @param {Object} opts.moduleConfig
	 * @param {Object} opts.tableConfig
	 * @param {Object} opts.abilities
	 * @param {Object} opts.scopedAbilities
	 * @param {Object} opts.options
	 * 		opts.options.showRtsAutoRefreshNotifications - to enable RTS auto-refresh notifications
	 * 		opts.options.exportUnsupportedViews
	 * 		opts.options.bannerSupportedViews
	 * 		opts.options.tablePaddingRequiredViews
	 * @description
	 *  - Sets props and initializes the component
	 *  - Current invocation: From the constructor if `opts` is passed by the child class during super call,
	 * 			when `this` context is not needed during `opts` construction
	 * 		``` const opts = { . . . };
	 * 				super(opts, ...args);
	 *  	```
	 * 	- Alternate invocation: Can be called directly from the child class after the super call,
	 * 			only if `this` context is needed during `opts` construction
	 * 		``` super(...args);
	 * 				const opts = { . . . options: { x: this.currentUser.x  }};
	 * 				this.setPropsAndInit(opts);
	 * 		```
	 */
	@action
	setPropsAndInit(opts) {

		let { moduleConfig, moduleServiceName, tableConfig, abilities = {}, scopedAbilities = {}, options } = opts;

		this.tableConfig = tableConfig;
		this.defaultSortColumns = this.tableConfig.SORT_PARAMS(this.intl).map(item => item.sortKey);
		this.abilities = abilities;
		this.scopedAbilities = scopedAbilities;
		this.permissions = {};

		let name, values;
		for ([name, values=[]] of Object.entries(abilities)) {
			this.permissions[name] = this.currentUser.hasAbilities(values);
		}
		// for ([name, values=[]] of Object.entries(scopedAbilities)) {
		// 	this.permissions[name] = this.currentUser.hasScopedAbilities(values, this.model);
		// }

		this.options = options;

		this.module = moduleConfig.module; // singular
		this.moduleConfig = {
			...moduleConfig,
			viewActions: this.viewActions,
			viewList: this.viewList
		};
		this.modulePlural = this.moduleConfig.modulePlural || pluralize(this.module);
		this.translatedModulePlural = this.intl.moduleName(this.modulePlural);

		this.moduleService = getOwner(this).lookup(`service:${moduleServiceName ?? pluralize(this.moduleConfig.module)}`);

		this.isRtsAutoRefreshNotificationsEnabled = this.options.showRtsAutoRefreshNotifications || false;

		if (this.isRtsAutoRefreshNotificationsEnabled) {
			this.moduleAutoRefreshService = getOwner(this).lookup(`service:sockets.${this.module}-list-auto-refresh-rts`);
		}

		this.init();
	}

	@action
	init() {
		this.initTask.perform();

		if(!this.options.isModuleFormFieldsNotRequired) {
			// Prefill moduleFields service on load without fields builder - to get info on fields (priority,status DD etc)
			if (this.isWorkspaceApplicable) {
				// fetch workspace specific fields based on filter data
				this.moduleFieldAPICallInstance = this.moduleFieldsService.fetchModuleFields.perform(this.moduleConfig.module, null, this.workspaceId);

				// to filter agents and groups in formCallback
				this.agentsGroupsService.selectedWorkspaceId = (this.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) // all workspaces is selected
					? this.currentUser.getPrivilegedWorkspaceIds(this.abilities.canView?.[0])
					: this.workspaceId;
			} else {
				this.moduleFieldAPICallInstance = this.moduleFieldsService.fetchModuleFields.perform(this.moduleConfig.module);
			}

			if(this.hasAdvancedFiltersFeature) {
				this.fetchAssociationEntitiesFormFields.perform();
			}
		}
		this.bindKeyboardShortcutsContext();
		// remove below code if details page developed
		this.resetLegacyShortcuts();

		// bind component updateHeaders to service callback for usage in reload necessary flow
		this.moduleService.updateHeaders = this.updateHeaders;
	}

	// Init API flows
	@task(function* initTask() {
		if (this.args.modelView) {
			let headers;

			/**
			 * For Alerts, we need to call headers API to get latest data always.
			 * In custom fields phase 2, Once etag is implemented, this will be removed.
			 */
			const shouldSkipCache = this.module === 'alert' && this.currentAccount.hasTempFeature('itom_alert_custom_fields');

			if(isPresent(this.moduleService?.tableHeaders) && !shouldSkipCache) {
				/**	As of now, it is needed in alerts module because, we are using header sorting.
				 *  whereas in ticket,problems and changes modules , header-dropdown sorting is being used
				 *  Issue: Why we want to add is_sortable?
				 * 	Reason : When we receive header information from the API, all the property names are in snake_case.
				 * 		Our Ember application converts these to camelCase using the ActiveModelAdapter.
				 * 		During this conversion, is_sortable is removed from the response and isSortable is added by the adapter.
				 * 		The converted response is then saved in localStorage.
				 * 		To minimize API calls, we retrieve the headers from localStorage instead of making another API call.
				 * 		However, if we push the payload back to Ember and try to fetch it again, isSortable is ignored.
				 * 		It appears that Ember only recognizes snake_case properties from the payload and ignores camelCase properties.
				 */
				let moduleTableHeaders =	this.moduleService.tableHeaders;
				if (this.moduleConfig.shouldHandleHeadersIsSortable) {
					moduleTableHeaders.forEach((header) => {
						header.is_sortable = this.tableConfig.SORTABLE_COLUMNS?.includes(header.key);
					});
				}
				this.store.pushPayload(`${this.module}TableHeader`, {
					[`${underscore(this.module)}_table_headers`]: moduleTableHeaders
				});
				headers = this.store.peekAll(this.moduleConfig.moduleTableHeader);
				this.afterInit(headers);
			} else {
				yield this.fetchHeaders.perform();
			}

			yield this.fetchModelContent.perform();
		}
	})
	initTask;

	afterInit(headers) {
		/*** No headers received. Abort flow. Error toastr already displayed. ***/
		if (isPresent(headers)) {
			if (this.moduleConfig.useTranslationForHeaders) {
				headers.forEach(header => {
					if (header.key) {
						const translationKey = `${this.moduleConfig.headersTranslationSuffix}${header.key}`;
						if (this.intl.exists(translationKey)) {
							header.label = this.intl.t(translationKey);
						}
					}
				})
			}
			this.updateHeaders(headers);
			this.headerIncludes = extractHeaderIncludes(headers, this.tableConfig.HEADERS_INCLUDE);
		}
	}

	// Get table headers
	@(task(function* fetchHeaders(fetchTable) {
		const headerModel = this.moduleConfig.moduleTableHeader;

		if(this.isWorkspaceApplicable){
			yield this.store.query(headerModel, { workspace_id: this.workspaceId })
				.then((headers) => {
					this.afterInit(headers);
					this.fetchedHeadersForWorkspaceId = this.workspaceId;
					fetchTable && this.fetchModelContent.perform();
				}).catch(() => {
					this.flashMessages.danger(this.intl.t('fs.tcpr_common.failure.table_headers_fetch'));
					return null;
				});
		}
		else{
			this.store.unloadAll(headerModel);
			yield this.store.findAll(headerModel)
				.then((headers) => {
					this.afterInit(headers);
				})
				.catch((/*e*/) => {
					this.flashMessages.danger(this.intl.t('fs.tcpr_common.failure.table_headers_fetch'));
					return null;
				});
		}
	}).restartable())
	fetchHeaders;

	// Get Entity list
	@(task(function* fetchModelContent() {
		try {
			// Prepare query params
			let queryParams = this.queryParams;

			if(queryParams?.order_by) {
				let orderTypeNotInHeader = false;
				if(this.hasSearchPlatformEnhancements) {
					//While switching WS, the previous view might have order_by with the prev WS field -> which will not be applicable for new WS view. Resetting to default order_by and redirecting
					orderTypeNotInHeader = !(this.sortableColumns.filter(column => column.sortKey == queryParams.order_by).map(column => column.name).length > 0);
				} else {
					//Handling case when advanced filter features is reverted - Backup
					orderTypeNotInHeader = !this.defaultSortColumns.includes(queryParams.order_by);
				}
				if(orderTypeNotInHeader) {
					this.setSortOrder({
						sortBy: 'created_at',
						dir: 'desc'
					});
					return;
				}
			}

			if (this.hasSearchPlatformEnhancements) {
				// check if per_page matches the per_page_count preference or default, if not then redirect page with correct per_page
				const perPagePref = this.currentUser.perPageCount
				if (perPagePref && !this.isSearchServiceDown) {
					if (queryParams?.per_page !== perPagePref) {
						this.setPerPageNav({ pageSize: perPagePref });
						return;
					}
				} else if (queryParams?.per_page !== this.tableConfig.PER_PAGE) {
					this.setPerPageNav({ pageSize: this.tableConfig.PER_PAGE });
					return;
				}
			}

			if (this.hasAdvancedFiltersFeature) {
				//At any point only either filter type will be present in queryParams
				if(this.advancedQueryHashForFilterIndex) {
					queryParams['advanced_query_hash'] = FieldUtils.processAdvancedQueryHashForAPI(this.advancedQueryHashForFilterIndex, this.moment, getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`]), false, this.module);
					queryParams['query_hash'] = null;
				} else if(this.queryHashForFilterIndex){
					queryParams['query_hash'] = FieldUtils.processQueryHashForAPI(this.queryHashForFilterIndex, this.moment, getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`]), false, this.module);
					queryParams['advanced_query_hash'] = null;
				}
			} else {
				queryParams['query_hash'] = FieldUtils.processQueryHashForAPI(this.queryHashForFilterIndex, this.moment, getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`]), false, this.module);
			}

			if (this.page > 1 || this.queryParams.query_hash !== null || (this.hasAdvancedFiltersFeature && this.queryParams.advanced_query_hash !== null)) {
				queryParams['cache'] = true;
			}

		// Get data
		let model = null;
		
		if (this.hasSearchPlatformFallbackSupport && this.isSearchServiceDown) {
			model = yield this.fetchFallbackModel();
		} else {
			model = yield this.fetchModel(queryParams);
			
			// Check for search service down (206 response with search_error)
			if (this.hasSearchPlatformFallbackSupport && model?.meta?.search_error) {
				this.handleSearchServiceDown(model);
				return; // Early return to trigger redirect
			}
		}

			// Update model
			this.model = model.toArray();

			// Retrying fetching tickets data as there can be a delay of ~7s to load data from DB to search service
			if(this.shouldRetryFetch) {
				return run.later(() => {
					this.retryFetchModelCount++;
					this.fetchModelContent.perform();
				}, getEnvValue({ prod: 2000, test: 100 }));
			}

			// Meta data
			this.highlightedRow = this.model?.[0];

			/*
			* With sort filter enhancements,
			*   ^ we will get 'count' in index API call (no need to make only=count call like before)
			*   ^ If search service is down, backend returns 206 with search_error and fallback data,
			*     we process the count using the old approach (checking has_next and making only=count call if needed)
			*/
			if(this.hasSearchPlatformEnhancements && !this.isSearchServiceDown) {
				this.actualTotalRecordCount = model?.meta?.count || 0;
				this.count = this.isTotalRecordLimitExceeded ? this.totalRecordLimit : this.actualTotalRecordCount;

				const totalNoOfPages = Math.ceil(this.count / this.perPage);
				this.hasNext = this.page < totalNoOfPages;
				if (this.count > 0 && model.length == 0) { // zero results due to deletion ? or invalid page encountered ?
					// try to auto-redirect to the possible valid page
					// - to prev-page in case of deletion flow,
					// - to page=1 in case of invalid page
					// this.setPageNav({ page: actualPageCount || 1 });
					const actualPageCount = Math.floor(this.count / this.perPage);
					this.setPageNav({ page: actualPageCount || 1 });
				}
			} else {
				this.hasNext = model?.meta?.has_next;
				// Get count
				this.handleCount.perform(model);
			}

			// Adjacent setup is done only for supported modules.
			if(ADJACENT_ITEMS_SUPPORTED_MODULES.includes(this.modulePlural)) {
				this.prepareAdjacentNavigation();
			}

			if(this.moveFocusToTableAfterDataLoad) {
				run.next(() => {
					this.bringFocusToTable();
					this.moveFocusToTableAfterDataLoad = false;
				});
			}

			// Auto refresh related setup
			if(this.isRtsAutoRefreshNotificationsEnabled) {
				this.resetAutoUpdateIcon(); 		// Resetting auto refresh icon on each row
				this.moduleAutoRefreshService?.currentEntities?.(this.currentViewEntityIds);
			}

		} catch (e) {
			const error = e?.errors?.[0];

			if(error?.detail?.field === 'search_service' && error?.detail?.code === 'page_limit_exceeded') {
				this.flashMessages.danger(this.pageLimitExceededMessage);
				const actualPageCount = Math.ceil(10000 / this.perPage);
				if (this.page !== 1) { // re-route to the last valid page
					this.setPageNav({ page: actualPageCount || 1 });
				}
			} else if(error?.field === 'filter' && error?.code == 'invalid_value') {
				this.redirectToDefaultViewOnError(this.intl.t('fs.common.module_views.invalid_view', { view: this.args.modelView.name }));
			} else {
				this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
			}
		}
	}).restartable())
	fetchModelContent;

	/**
	 * Fetch model using fallback database (when search service is down)
	 * @returns {Object} Model instance
	 */
	fetchFallbackModel() {
		if (this.fallbackDbModel) {
			// Use cached fallback model (first load after redirect)
			const model = this.fallbackDbModel;
			this.fallbackDbModel = null;
			return model;
		}
		
		// Pagination OR fallbackDbModel is missing - make API call with minimal params
		const searchFallbackParams = this.getSearchFallbackQueryParams();
		return this.store.query(this.module, searchFallbackParams);
	}

	/**
	 * Fetch model using normal search service path
	 * @param {Object} queryParams - Query parameters for the API call
	 * @returns {Object} Model instance
	 */
	fetchModel(queryParams) {
		if (typeof this.customFetchModelContent === 'function') {
			return this.customFetchModelContent(queryParams);
		}
		
		return this.store.query(this.module, {
			...queryParams
		});
	}

	/**
	 * Get query params for search service fallback scenario
	 * Returns minimal params needed when search service is down
	 * Only sends: page, per_page, view ID, workspace_id, and include
	 * Excludes: sorting, filters, query_hash, advanced_query_hash
	 */
	getSearchFallbackQueryParams() {
		const params = {
			page: this.page,
			per_page: this.perPage,
			[this.moduleConfig.apiViewIdKey]: this.moduleConfig.defaultView
		};

		// Add workspace_id if in multi-workspace mode
		if(this.isWorkspaceApplicable) {
			params.workspace_id = this.workspaceId;
		}

		// Add include params for table columns
		if (isPresent(this.headerIncludes)) {
			params.include = this.headerIncludes;
		}

		return params;
	}

	/**
	 * Handle search service down scenario (206 response with search_error)
	 * Stores the fallback data and redirects to default view
	 */
	handleSearchServiceDown(model) {
		// Store the fallback model data for use after redirect
		this.fallbackDbModel = model;
		this.isSearchServiceDown = true;
		
		// Redirect to default view with error message
		this.redirectToDefaultViewOnError(this.intl.t('fs.errors.service_down'), true);
	}

	@(task(function* handleCount(model) {
		// Optimization done:  Fetch count only on backend acknowledgement
		if (model?.meta?.has_next) { // 1 to n-1 pages ?
			const modelCount = yield this.fetchModelCount.perform(this.args.modelView?.id);

			if (modelCount !== null) {
				this.count = modelCount;
			}
		} else { 									 // last nth page ?
			if (model.length > 0) {
				this.count = (model?.meta?.offset || 0) + model.length;
			} else { 								 // zero results due to deletion ? or invalid page encountered ?
				const actualPageCount = Math.floor(this.count / this.perPage);
				this.count = 0;

				// try to auto-redirect to the possible valid page
				// - to prev-page in case of deletion flow,
				// - to page=1 in case of invalid page
				// this.setPageNav({ page: actualPageCount || 1 });
				if (this.page !== 1) { // re-route to page-1 if invalid page
					this.setPageNav({ page: actualPageCount || 1 });
				}
			}
		}
	}).restartable())
	handleCount;

	// Get count
	@(task(function* fetchModelCount(view) {
		let params = {
				only: 'count',
				[this.moduleConfig.apiViewIdKey]: view,
				query_hash: FieldUtils.processQueryHashForAPI(
					this.queryHashForFilterIndex,
					this.moment,
					getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`])
				)
			};

		if(this.isWorkspaceApplicable) {
			params.workspace_id = this.workspaceId;
		}

		return yield this.store
			.query(this.module, params)
			.then((res) => {
				return res.meta.count;
			})
			.catch((/*e*/) => {
				this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
				return null;
			});

	}).restartable())
	fetchModelCount;

	@(task(function* () {
		yield this.fetch.request(this.moduleConfig.API.associationFields)
		.then((results) => {
			this.associationEntitiesFormFields = results;
		})
		.catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		})
	}).restartable())
	fetchAssociationEntitiesFormFields;

	@(task(function* (entities) {
		let ids = entities.map(entity => entity.displayId);

		yield entities[0].unwatch({ ids })
			.then(() => {
				if(ids.length === 1) {
					const singleUnwatchMsg = this.hasSearchPlatformEnhancements ? `fs.tcpr_common.bulk_actions.unwatch_entities_single_shortly.${this.module}` : `fs.tcpr_common.bulk_actions.unwatch_entities_single.${this.module}`;
					this.flashMessages.success(this.intl.t(singleUnwatchMsg, { count: ids.length }));
				} else {
					const bulkUnwatchMsg = this.hasSearchPlatformEnhancements ? `fs.tcpr_common.bulk_actions.unwatch_entities_multiple_shortly.${this.modulePlural}` : `fs.tcpr_common.bulk_actions.unwatch_entities_multiple.${this.modulePlural}`;
					this.flashMessages.success(this.intl.t(bulkUnwatchMsg, { count: ids.length }));
				}

				this.fetchModelContent.perform();
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
				return null;
			});

	}).drop())
	unWatchEntities;

	redirectToDefaultViewOnError(flashErrorMessage, isSearchServiceDown = false) {
		this.flashMessages.danger(flashErrorMessage);
		this.resetParamsFromStorage();//Clear any query params that might require search service

		run.later(() => {
			const queryParams = isSearchServiceDown ? { 'per_page': this.tableConfig.PER_PAGE } : {};
			const modelId = { id: this.moduleConfig.defaultView };

			this.updateIndexPage(queryParams, modelId);
		}, 500);
	}

	bindKeyboardShortcutsContext() {
		// Default ones
		this.tpcrListShortcutsService.setModuleContext(this.moduleConfig.modulePlural, {
			addNote: this.addNote,
			addTask: this.addTask,
			deleteEntity: this.deleteEntity,
			pickupEntity: this.pickupEntity,
			showHoverCard: this.showHoverCard
		});

		// Additional ones
		// if (!this.options?.shortcutsServiceContexts) return;

		// let name, context;
		// for ([name, context] of Object.entries(this.options.shortcutsServiceContexts)) {
		// 	let service = getOwner(this).lookup(`service:${name}`);

		// 	service && isPresent(context) && (service.context = context);
		// }
	}

	// Removing row specific refresh icon - (This is already invoked within flag check)
	resetAutoUpdateIcon() {
		if (!isEmpty(this.model)) {
			this.model?.forEach((entity) =>
				entity.isAutoUpdated && set(entity, 'isAutoUpdated', false)
			);

			// For resetting entity update, create counts, hide auto refresh button
			this.moduleAutoRefreshService?.resetEntities?.();
		}
	}

	// transitionToRoute in controller with 'selectedView' with query params
	updateIndexPage(params = {}, view = null) {
		this.args?.updateIndexPage(params, view || this.args?.modelView);
	}

	currentRowCallback() {
		// when going up/down via shortcut, close if any hover card is already open
		document.querySelectorAll('.subject-card-wrapper')
			.forEach((row) => {
				if (row.querySelector('.subject-card-content')?.classList?.contains('ember-tooltip-show')) {
					row.querySelector('.handle-subject-hover-card')?.dispatchEvent(new Event('focusout'));
				}
			});
	}

	@action
	updateHeaders(headers) {
		this.columnCustomizer?.closeColumnCustomizer?.();
		this.headers = headers;

		this.headerIncludes = extractHeaderIncludes(headers, this.tableConfig.HEADERS_INCLUDE);

		this.moduleService.tableHeaders = headers.toArray().map((header) => {
			header = transformHeaderToAPIFormat(header);
			header.id = header.name;
			return header;
		});

	}

	// Check and navigate to details page only every subject cell click
	@action
	rowClickCallback(entity, event) {
		let isHoverCardContent = event.target.closest('.subject-card-content');

		// if subject card wrapper is click go to details page
		if(event.target.classList.contains('subject-card-wrapper') && !isHoverCardContent) {
			this.navigateToDetails({ event }, entity);
		}

		return false;
	}

	@action
	goToView(view, e) {
		e.preventDefault();
		this.args.modelView.rollbackAttributes();
		this.listPageCallback('reset', { id: view });
	}

	@action
	onTableDestroy() { }

	@action
	onFilterToggleInsert() {
		const filterToggleEl = document.querySelector('#view-query-form-trigger');
		hookDynamicBannerBasedCalc(filterToggleEl);
	}

	@action
	toggleSidebar() {
		this.showSidebar = !this.showSidebar;
		this.moduleService.viewQueryFormPref = this.showSidebar;
		this.viewQueryFormPref = this.showSidebar;

		// reset drag handlers when there is a toggle
		window.dispatchEvent(new Event('table-adjust'));
	}

	@action
	setPageNav({ page }) { // page: updated page number
		this.moduleService.pageParamsPref = { ...this.moduleService?.pageParamsPref || {}, page};

		this.resetAutoUpdateIcon();
		this.updateIndexPage({ ...this.queryParams, page });
		this.moveFocusToTableAfterDataLoad = true;
	}

	@action
	setPerPageNav({ pageSize }) { // pageSize: updated page size
		// Always reset page to 1 on per page change
		this.moduleService.pageParamsPref = { ...this.moduleService?.pageParamsPref || {}, page: 1, per_page: pageSize };

		this.resetAutoUpdateIcon();
		this.updateIndexPage({ ...this.queryParams, page: 1, per_page: pageSize });
		this.moveFocusToTableAfterDataLoad = true;
	}

	@action
	sortPaginate({ page, dir, sortBy }) {
		this.moduleService.pageParamsPref = { ...this.moduleService?.pageParamsPref || {}, order_by: sortBy, order_type: dir };

		this.updateIndexPage({
			...this.queryParams,
			page, // retain the same page on sort
			order_by: sortBy,
			order_type: dir,
		});
	}

	setSortOrder({ dir, sortBy }) {
		this.moduleService.pageParamsPref = { ...this.moduleService?.pageParamsPref || {}, order_by: sortBy, order_type: dir };

		this.updateIndexPage({
			...this.queryParams,
			page: 1,
			order_by: sortBy,
			order_type: dir,
		});
	}

	@action
	openExportModal() {
		this.exportModalActive = !this.exportModalActive;
	}

	@action
	exportModalCallback(modalState) {
		this.exportModalActive = modalState;
	}

	/**
	 * columnCustomizerCallback
	 *
	 * @description Updates headers data, with optional tickets model fetch
	 * @param {Object} param {headers: Object, updateModel: Boolean}
	 * `headers` - updated headers model data
	 * `updateModel`
	 *  	- TODO:  true for column customizer save with add/delete columns
	 * 		- TODO: false for column customizer save with frozen columns update only
	 * 		- false for resize/freeze cols flows
	 */
	@action
	async columnCustomizerCallback({ headers:updatedHeaders, updateModel }) {
		this.updateHeaders(updatedHeaders);

		if (updateModel) {
			// collect headerIncludes to be sent along with fetchModelContent
			this.headerIncludes = extractHeaderIncludes(updatedHeaders, this.tableConfig.HEADERS_INCLUDE);

			if (this.isRtsAutoRefreshNotificationsEnabled) {
				// For resetting entity update, create counts, hide auto refresh button
				this.moduleAutoRefreshService?.resetEntities?.();
			}

			// reload table content
			await this.fetchModelContent.perform();
		}
	}

	@action
	viewQueryFormCallback(queryHash, fromAdvancedViewQueryComp) {
		// update queryHash in localStorage/sessionStorage
		if(this.hasAdvancedFiltersFeature) {
			if(fromAdvancedViewQueryComp) {
				this.moduleService.viewAdvancedQueryHash = jsonStringify(queryHash);
				this.moduleService.viewQueryHash = null;
			} else {
				this.moduleService.viewQueryHash = jsonStringify(queryHash);
				this.moduleService.viewAdvancedQueryHash = null;
			}
		} else {
			this.moduleService.viewQueryHash = jsonStringify(queryHash);
		}

		// When view is applied
		// Always reset page to 1 on query change
		this.updateIndexPage({ ...this.queryParams, page: 1 });
		this.moveFocusToTableAfterDataLoad = true;
		this.moduleService.pageParamsPref = { ...this.moduleService?.pageParamsPref || {}, page: 1 };

		// Updating filter values in Entity Auto refresh
		if(this.isRtsAutoRefreshNotificationsEnabled) {
			this.moduleAutoRefreshService?.updateFilters?.(this.args.modelView, this.hasSearchPlatformEnhancements);
		}
	}

	/* RTS related actions - will be invoked by the auto-refresh supported components only */

	// Handling auto refresh button click event
	@action
	async onAutoRefreshReload(){
		await this.fetchModelContent.perform(); // reload table content
	}

	// To set refresh icon on updated ticket row
	@action
	onEntityAutoUpdated(updatedIds){
		document.getElementById('refresh-notification-btn')?.focus();

		this.model?.forEach((entity) =>{
			const isAutoUpdateRow = updatedIds.includes(entity.id);
			isAutoUpdateRow && set(entity, 'isAutoUpdated', true);
		});
	}

	/* -- */

	@action
	filtersListCallback() {
		this.filtersListLoaded = true;
	}

	resetParamsFromStorage() {
		this.moduleService?.clearViewQueryHash?.();
		this.moduleService?.clearPageParams?.();
		this.moduleService?.clearViewSelected?.();
	}

	@action
	async listPageCallback(type, view = null) {
		this.args?.resetViewQueryParams?.();
		this.resetParamsFromStorage();

		this.columnCustomizer.closeColumnCustomizer?.();
		this.headers = this.store.peekAll(this.moduleConfig.moduleTableHeader);

		if (type === 'new') {
			// when a view is created, update session storage with created view id
			this.moduleService.viewSelected = view.id;
			this.updateIndexPage({}, view);
		} else if (type === 'delete') {
			this.updateIndexPage({}, { id: this.moduleConfig.defaultView });
		} else if(type === 'update' || type === 'cancel') {
			this.moduleService.viewSelected = this.args.modelView.id;
			this.updateIndexPage({}, this.args.modelView);
		} else if(type === 'redirect') {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			const unKnownRecord = this.store.peekRecord(this.moduleConfig.moduleViewModel, view.id);
			if (unKnownRecord) this.store.unloadRecord(unKnownRecord);
			AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.default_view_loading'));
			this.updateIndexPage({}, { id: this.moduleConfig.defaultView });
		} else if(type === 'reset') {
			if(this.isSearchServiceDown) {//Try to hit search service again while moving to a diff view
				this.isSearchServiceDown = false;
				this.fallbackDbModel = null;
			}
			this.updateIndexPage({}, { id: view.id });
		}

		if (this.isRtsAutoRefreshNotificationsEnabled) {
			// Resetting Autorefresh icon on each row
			this.resetAutoUpdateIcon();

			// Updating filter values in Ticket Auto refresh
			this.moduleAutoRefreshService?.updateFilters?.(this.args.modelView, this.hasSearchPlatformEnhancements);
		}
	}

	@action
	async onViewChange() {
		//TODO: Handle Fetch headers + Handle reset rollback attributes

		this.setModelViewMeta && await this.setModelViewMeta.perform();
		if(this.isWorkspaceApplicable){
			if(this.fetchedHeadersForWorkspaceId === this.workspaceId) // workspace headers are already fetched
				await this.fetchModelContent.perform();
			else
				await this.fetchHeaders.perform(true); // fetch workspace headers and tickets
		}
		else{
			await this.fetchModelContent.perform();
		}
	}

	@action
	onHeaderColumnsResize(resizedColumn) {
		this.moduleService.tableColumnWidthPref = {
			...this.moduleService.tableColumnWidthPref,
			...{ [resizedColumn.name]: resizedColumn.width }
		};
	}

	@action
	openBulkFailedEntityModal(){
		this.updateModal('bulkActionsFailedEntityModal', true);
	}

	// Dynamic params: bulkActionsFailedEntityModal,bulkActionsModal,bulkFailedItemsInfo,bulkSelectedItems,
	@action
	updateModal(...params) { // [attr, value]
		set(this, params[0], params[1]);
	}

	@action
	setChildReference(component, childReference) {
		this.childReferences[component] = childReference;
	}

	@action
	async moveWorkspaceSuccessCallback() {
		await this.fetchModelContent.perform();
	}

	@action
	async onBulkActionSuccessCallback() {
		await this.fetchModelContent.perform();
	}

	@action
	renderDeleteComponent(actionType, shouldShowConfirm) {
		this.deleteComponentActionType = actionType;
		this.showDeleteConfirmation = shouldShowConfirm;
		this.isDeleteLikeAction = true;
	}

	@action
	resetDeleteRelatedAttrs() {
		this.deleteComponentActionType = this.showDeleteConfirmation = this.isDeleteLikeAction = null;
		this.isDeleteLikeAction = false;
		this.showDeleteConfirmation = false;
	}

	/**
	 * PCR list shortcuts functionality
	 */
	@action
	showHoverCard(event) {
		const highlightedRow = document.querySelector('tr.highlight-marker .subject-card-wrapper');
		const hoverCard = highlightedRow.querySelector('.subject-card-content');

		const highlightedRowTarget = highlightedRow.querySelector('.ember-tooltip-target');
		const isExistingCardOpen = this.moduleService.subjectCellCardComponentRef?.tooltipAttr.target === highlightedRowTarget;

		if (this.moduleService.subjectCellCardComponentRef && !isExistingCardOpen) {
			this.moduleService.subjectCellCardComponentRef.showTooltip = false;
		}

		if (!isExistingCardOpen && highlightedRow && !hoverCard ||
			!hoverCard?.classList?.contains('ember-tooltip-show')) {
			// prevent multiple card from getting shown
			document.querySelectorAll('.handle-subject-hover-card').forEach(row => {
				if(highlightedRow !== row.parentElement) {
					row.dispatchEvent(new Event('focusout'));
				}
			});

			highlightedRow.querySelector('.handle-subject-hover-card').focus();
			// to fix the scroll using keyboard shortcuts
			if (window.mode === "modern-ui") {
				highlightedRow.scrollIntoView({ block: 'nearest' });
			}
		}
		event.preventDefault();
	}

	navigateToDetails(options, entityRecord) {
		let { module, router, currentAccount, highlightedRow: entity } = this;
		navigateToModuleDetails({
			...options, module, entity: (entityRecord || entity), router, currentAccount
		});
	}

	// Handled for ember pjax transitions on ticket list page
	// once ember details page developed it can be removed
	resetLegacyShortcuts() {
		window.jQuery?.(document).trigger('shortcuts:destroy');
		window.jQuery?.(document).trigger('shortcuts:invoke');
	}

	// Sets list view adjacent data into LS storage for navigation in details view.
	prepareAdjacentNavigation() {
		// Deleted items does not support adjacent navigation feature.
		if(ADJACENT_ITEMS_UNSUPPORTED_VIEWS.includes(this.moduleService.viewSelectedFromStorage?.view)) {
			this.moduleService.clearAdjacentItemsList();
		} else {
			// Adjacent Items relies on displayId of the module.
			this.moduleService.adjacentItemsList = {
				resourceList: this.model?.map(obj => +obj.displayId),
				workspaceId: this.workspaceId,
				page: this.page || 1,
				hasNextPage: this.hasNext || false
			}
		}
	}

	/**
	 * Common shortcuts functionality in pcr list
	 */

	@action
	deleteEntity() {
		if (this.permissions?.canDelete && !this.isTrashFilter) {
			this.renderDeleteComponent('delete');
		}
	}

	@action
	pickupEntity(isFromPickUpToolbarBtn) {
		if (this.permissions?.canEdit && (isFromPickUpToolbarBtn || this.highlightedRow.isEditable)) {
			let group = { id: null, name: null };
			let agent = { id: null, name: null };

			const isPickupAction = true;
			const isPickupFromShortCut = !isFromPickUpToolbarBtn;
			this.childReferences.assignTo?.updateSelectedGroupAgent?.perform(group, agent, null, null, isPickupAction, isPickupFromShortCut);
		}
	}

	@action
	addNote() {
		// current_tab=notes&page=list will be constructed if sent in below array format
		this.canApplyShortcutOnRow && this.navigateToDetails({
			queryParamName: ['current_tab', 'source_page'], urlHashParam: ['notes', 'list']
		});
	}

	@action
	addTask() {
		// current_tab=tasks&page=list will be constructed if sent in below array format
		this.canApplyShortcutOnRow && this.navigateToDetails({
			queryParamName: ['current_tab', 'source_page'], urlHashParam: ['tasks', 'list']
		});
	}

	/* --- */

	/**
	 * `keyboardShortcutHandler` method used to do respective things input from the ember-table-wrapper component
	 *
	 * @param {*} rows row(s) which are selected or highlighted
	 * @param {*} rowAction based on the rowAction, respective function should be done.
	 * eg. prev, next etc..
	 */
	@action
	keyboardShortcutHandler(rows, rowAction) {
		switch (rowAction?.action) {
			case 'prev':
				this.page > 1 && this.setPageNav({ page: this.page - 1 });
				break;

			case 'next':
				this.hasNext && this.setPageNav({ page: this.page + 1 });
				break;

			case 'enter':
				this.navigateToDetails();
				break;

			case 'highlight':
				this.highlightedRow = rows; // singular
				this.currentRowCallback();  // to hide hover card if already present
				break;

			default:
				this.selectedRows = rows; // plural
		}
	}

	@action
	bringFocusToTable(){
		document.querySelector(this.elementToFocusAfterTableRefresh)?.focus();//move the focus to the start of the table after data change
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.tpcrListShortcutsService.resetModuleContext(this.modulePlural);

		// remove below code if details page developed
		this.resetLegacyShortcuts();
  }
}
