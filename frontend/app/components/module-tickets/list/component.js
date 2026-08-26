import Component from '@glimmer/component';

import { run } from '@ember/runloop';
import { equal, reads } from 'macro-decorators';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action, computed, set } from '@ember/object';
import { getOwner } from '@ember/application';
import { isEmpty, isPresent } from "@ember/utils";

import { task } from 'ember-concurrency';
import { keyResponder } from 'ember-keyboard';

import AllyUtils from 'freshservice/utils/ally-utils';
import FieldUtils from 'freshservice/utils/field-utils';

import { hookDynamicBannerBasedCalc, jsonStringify, openUrl, reInitWorkspaceInlineManual, getEnvValue } from 'freshservice/utils/common';
import { transformHeaderToAPIFormat } from 'freshservice/utils/tcpr/common';
import { tableHeadersBuilder, sortableColumnsArrayBuilder, extractHeaderIncludes } from 'freshservice/utils/ember-table-utils';
import { getCustomDateFields, moduleListPageFeatures, getProcessedWorkspaceId, isWorkspaceMultiSelect } from 'freshservice/utils/module-view';
import { getWorkspaceIdsFromSelectedView } from 'freshservice/utils/workspace';
import { URLS } from 'freshservice/constants/ticket';
import { CREATED_BY_FIELD, LOAD_SAMPLE_DATA_MAX_RETRY_COUNT, FILTER_VIEW_TYPE } from 'freshservice/constants/module-view';
import { TICKET_ADV_FILTER_ENHANCEMENT_FIELDS, TICKET_RESOLUTION_NOTES, SKILL } from "freshservice/constants/common/export_module_fields";
import { MERGE_SEARCH_ENTITIES } from 'freshservice/constants/tickets/merge-tickets';
import { MODULE_CONFIG } from 'freshservice/constants/tickets/module-config';
import { TABLE_CONFIG } from 'freshservice/constants/tickets/table-config';
import { ABILITIES_TO_PERFORM_BULK_ACTIONS } from 'freshservice/constants/tickets/bulk-actions';
import { AGENT_SCOPES, TOTAL_RECORD_LIMIT } from 'freshservice/constants/tickets/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID, WORKSPACE_MOVE_TOPIC_ID } from 'freshservice/constants/workspace/common';
import { CONFIRMATION_MODAL_CONFIGS, DELETE_STATUS_INCIDENT_TICKET, SPAM_STATUS_INCIDENT_TICKET, SPAM_WITH_STATUS_INCIDENT_TICKET } from 'freshservice/constants/tickets/details';
import extendForMSP, { EXTENSION_TYPE } from 'freshservice/decorators/extend-for-msp';

const GENERIC_ERROR = "fs.errors.something_went_wrong";
/**
 * class ModuleTicketsListComponent
 *
 * Initial Render Flow:
 * 1. Fetch `api/_/tickets/headers` to get the column data and 'include' headers
 * 2. Construct table headers with the above response
 * 3. Fetch `api/_/ticket_filters/:id` to get current view data and render async
 * 3. Fetch `api/_/tickets` with `include` param along with other query params
 * 4. If `meta.next_page`, fetch count via `api/_/tickets?only=count` and render table
 */
@keyResponder
export default class ModuleTicketsListComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service router;
	@service moment;
	@service cookies;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;
	@service columnCustomizer;
	@service('tickets') ticketsService;
	@service('agents-groups') agentsGroupsService;
	@service('module-fields') moduleFieldsService;
	@service('keyboard-shortcuts.tpcr-list') tpcrListShortcutsService;
	@service('keyboard-shortcuts.ticket-list') ticketListShortcutsService;
	@service('sockets.ticket-list-auto-refresh-rts') ticketAutoRefresh;

	@reads('currentUser.isRtl') isRtl;
	@reads('ticketsService.findOldestSREntity') findOldestSREntity;

	@equal('args.modelParams.view', 'spam') isSpamFilter;
	@equal('args.modelParams.view', 'deleted') isTrashFilter;
	@equal('args.modelParams.view', 'monitored_by') isWatchFilter;  // "Tickets I'm Watching"
	@equal('args.modelParams.view', 'ticket_shared_with_me') isTicketsSharedWithMeFilter;

	@tracked count = 0;
	@tracked actualTotalRecordCount = 0;
	@tracked model = null;
	@tracked headers = []; // contains 'display_id' header also, though not rendered in table, later
	@tracked selectedRows;
	@tracked openExecuteScenarioModal = false;
	@tracked highlightedRow;
	@tracked hasNext = false;
	@tracked filtersListLoaded = false;
	@tracked headerIncludes = "";
	@tracked bulkActionsModal = false;
	@tracked exportModalActive = false;
	@tracked bulkActionsFailedTicketsModal = false;
	@tracked showSidebar = this.ticketsService.viewQueryFormPref ?? true;
	@tracked archiveTicketAfter = null;
	@tracked confirmModalActionName;
	@tracked showActionConfirmation = false;
	@tracked bulkActions;
	@tracked isSearchServiceDown = false;
	@tracked retryCount = 0;
	@tracked moveTicketModal = false;
	fallbackDbModel = null;
	associationEntitiesFormFields = {};
	moduleFieldAPICallInstance = null;
	learnMoreLink = window.Kbase.fetchLink('ticket_list', ['export', 'learn_more']);
	totalRecordLimit = TOTAL_RECORD_LIMIT;

	get isModernUI() {
		return window.mode === 'modern-ui';
	}

	viewActions = {
		permissions: {
			canCreateAndUpdateView: this.currentUser.hasAbility('manage_tickets')
		}
	};
	viewList = {
		burgerMenuCustomClass: 'module-view-list',
		menuTriggerCustomClass: 'module-view-list-trigger'
	};
	moduleConfig = { ...MODULE_CONFIG, viewActions: this.viewActions, viewList: this.viewList, showNoAgentAssignInfo: true };
	module = this.moduleConfig.module;
	linkParams = this.moduleConfig.linkParams;
	modulePlural = this.moduleConfig.modulePlural;
	moduleCapitalized = this.moduleConfig.moduleCapitalized;
	modulePluralCapitalized = this.moduleConfig.modulePluralCapitalized;
	loadedView = this.args.modelParams.view;
	moveFocusToTableAfterDataLoad = false;
	hasCreatedByFieldFeature = this.currentAccount.hasTempFeature('created_by_field');
	listPageFeatures = moduleListPageFeatures(this.module, this.currentAccount);
	isWorkspaceMultiSelectEnabled = isWorkspaceMultiSelect(this.currentAccount, this.module);

	mergeSearchEntities = MERGE_SEARCH_ENTITIES;
	sortParams = TABLE_CONFIG.SORT_PARAMS(this.intl);
	defaultSortColumns = this.sortParams.map(item => item.sortKey); //ex : ['due_by', 'created_at', 'updated_at', 'priority', 'status']
	urls = URLS;
	rowGreyOutConditions = TABLE_CONFIG.ROW_GREY_OUT_CONDITIONS; // Grey out closed/resolved rows
	// Fallback to cookie value if not available, in the first pass
	@tracked viewQueryFormPref = this.ticketsService.viewQueryFormPref || JSON.parse(this.cookies.read("ticket-filter-closed") || null);

	childReferences = {};

	get hasClientAclEnabled() {
		return this.currentAccount.hasTempFeature('msp_client_acl');
	}

	get canUpdatePerPage() {
		return !this.isSearchServiceDown;
	}

	get enableDragDropFreezeColumns() {
		return !TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN.hidden;
	}

	get canViewTicket() {
		return this.currentUser.hasAbility('manage_tickets');
	}

	get canExportTicket() {
		if(this.hasClientAclEnabled) {
			// For MSP, canExportTicket will be called even there is no workspace selected in the filter.
			// So we need to check if the global workspace is selected and get privileged workspace ids for export_tickets privilege.
			if(!this.currentAccount.isMultiWorkspaceMode) {
				return this.currentUser.hasAbility('export_tickets', this.workspaceId);
			}
			return (this.workspaceIdsInFilter?.[0] === GLOBAL_WORKSPACE_DISPLAY_ID) ? this.currentUser.getPrivilegedWorkspaceIds('export_tickets').length > 0 : this.currentUser.hasAbility('export_tickets', this.workspaceIdsInFilter);
		}
		return this.currentUser.hasAbility('export_tickets', this.workspaceId);
	}

	get canEditTicket() {
		return this.currentUser.hasAbilities(ABILITIES_TO_PERFORM_BULK_ACTIONS) && !this.isReadOnlyView;
	}

	// Used to decide when to show bulk actions toolbar, render selectAll checkbox, row checkboxes
	get canPerformBulkActions() {
		return this.canEditTicket || (this.canViewTicket && this.isWatcherFilter);
	}

	// Used to add 'no-row-selection' class to table wrapper,
	// in case of view - only mode, to add any css adjustments if needed
	get canViewOnly() {
		return this.canViewTicket && !this.canEditTicket;
	}

	get isArchivedView() {
		// archived tickets are stored in lego
		return this.args.modelView?.id === this.moduleConfig.archivedView;
	}

	get canApplyShortcutOnRow() {
		return !this.isArchivedView && this.highlightedRow;
	}

	// FOR TASKS ON PAGE LOAD & INITIAL SHIMMER
	get isInitDataLoading() {
		return this.initTask.isRunning || this.shouldRetryFetch;
	}

	// FOR FADE LOADER, NO MORE SHIMMERS AFTER INITIAL LOAD
	get isDataLoading() {
		return this.fetchModelContent.isRunning || this.fetchHeaders.isRunning;
	}

	get isAgentsGroupsFetchPending() {
		return this.agentsGroupsService.isRunning;
	}

	get isModuleFieldsFetchPending() {
		return this.moduleFieldAPICallInstance?.isRunning;
	}

	get isAssociationEntitiesFieldsFetchPending() {
		return this.fetchAssociationEntitiesFormFields.isRunning;
	}

	get filterDependenciesLoaded() {
		return !this.ticketsService.isViewLoading &&
		!this.isAgentsGroupsFetchPending &&
		!this.isModuleFieldsFetchPending &&
		!this.isAssociationEntitiesFieldsFetchPending;
	}

	get isReadOnlyView() {
		return MODULE_CONFIG.readOnlyViews.includes(this.args.modelView?.id);
	}

	get showCreateTicketEmptyState() {
		return this.args.modelView?.id === MODULE_CONFIG.defaultView;
	}

	get pageParams() {
		return this.ticketsService?.pageParamsPref || {};
	}

	get archivalBannerText() {
		return this.intl.t('fs.tickets.archived_banner', { archiveTicketAfter: this.archiveTicketAfter })
	}

	get tableSortType() {
		return (this.sortableColumns.length) ? 'header-dropdown' : 'dropdown';
	}

	get applySortFilterEnhancementsForTheView() {
		return !this.isArchivedView;//Archived view data is not available in search platform as of now
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get exportAdditionalFields() {
		let additionalFields = [];
		additionalFields.push(TICKET_RESOLUTION_NOTES(this.intl));
		if(this.hasCreatedByFieldFeature) {
			additionalFields.push(CREATED_BY_FIELD(this.intl));
		}
		if(this.currentAccount.isAgentSkillDataConfigured) {
			additionalFields.push(SKILL(this.intl));
		}
			additionalFields = [...additionalFields, ...TICKET_ADV_FILTER_ENHANCEMENT_FIELDS(this.intl)];
		return additionalFields;
	}

	@computed('args.modelParams.page')
	get page() {
		return +this.pageParams?.page || 1;
	}

	@computed('args.modelParams.per_page')
	get perPage() {
		if (!this.isSearchServiceDown) {
			return +this.pageParams?.per_page || this.currentUser.perPageCount || TABLE_CONFIG.PER_PAGE;
		}
		// In fallback mode, use default per_page only
		return TABLE_CONFIG.PER_PAGE;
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
		if(isEmpty(this.ticketsService.viewQueryHash)) return null;
		return jsonStringify(this.ticketsService.viewQueryHash);
	}

	get advancedQueryHashForFilterIndex() {
		if(isEmpty(this.ticketsService.viewAdvancedQueryHash)) return null;
		return jsonStringify(this.ticketsService.viewAdvancedQueryHash);
	}

	@extendForMSP(EXTENSION_TYPE.PARENT)
	get showExportButton() {
		const isGlobalWsSelected = this.hasClientAclEnabled ? this.workspaceIdsInFilter?.[0] === GLOBAL_WORKSPACE_DISPLAY_ID : this.workspaceId == GLOBAL_WORKSPACE_DISPLAY_ID;
		if(!isGlobalWsSelected && !this.canExportTicket) return false;
		return this.model?.length && !['spam', 'deleted'].includes(this.args.modelParams.view) && !this.isSearchServiceDown;
	}

	get elementToFocusAfterTableRefresh() {
		//Take the focus to the table after the table content is refreshed
		return (this.model.length > 0) ? '.column-customizer-btn' : '#default-state-container a';
	}

	// `@computed` is necessary tp invoke auto-width extender and auto-fixer logics
	// in ember - table - utils dynamically to handle table with/without filter right pane use cases
	@computed('headers', 'viewQueryFormPref', 'args.modelParams.view', 'initTask.isRunning')
	get columns() {
		if (isEmpty(this.headers)) {
			return {};
		}

		let filteredHeaders = this.headers.filter(h => h.name !== "display_id"); // since display_id gets combined with subject column
		const CHECKBOX_COLUMN = this.canPerformBulkActions && { ...TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN };

		let tableHeaders = tableHeadersBuilder({
			headers: filteredHeaders,
			tableConfig: TABLE_CONFIG,
			checkboxColumn: CHECKBOX_COLUMN,
			fixedColsDragHandleColumn: TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
			service: this.ticketsService
		});

		//Since archived view data is not available in search platform as of now, we can only support sorting on these columns(db)
		if(this.isArchivedView) {
			tableHeaders.forEach(column => set(column, 'isSortable', this.defaultSortColumns.includes(column.sortKey)));
		}
		else if(this.isSearchServiceDown) { //Disable all column sorting for search down time scenario
			tableHeaders.forEach(column => set(column, 'isSortable', false));
	 	}

		return tableHeaders;
	}

	@computed('headers', 'args.modelParams.view', 'initTask.isRunning')
	get sortableColumns() {
		if (isEmpty(this.headers)) {
			return {};
		}

		let sortableHeaders = sortableColumnsArrayBuilder({
			headers: this.headers,
			tableConfig: TABLE_CONFIG
		});

		//Since archived view data is not available in search platform as of now, we can only support sorting on these columns(db)
		if(this.isArchivedView) {
			sortableHeaders = sortableHeaders.filter(column => this.defaultSortColumns.includes(column.sortKey));
		}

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
			[MODULE_CONFIG.apiViewIdKey]: this.args.modelView?.id || MODULE_CONFIG.defaultView
		};

		if(this.applySortFilterEnhancementsForTheView) {
			params.advanced_query_hash = this.advancedQueryHashForFilterIndex;
		}

		if (isPresent(this.headerIncludes)) {
			params.include = this.headerIncludes;
		}

		if(this.isMultiWorkspaceMode){
			params.workspace_id = this.workspaceId;
		}

		return params;
	}

	get isFilterSupportedView() {
		let unSupportedViews = MODULE_CONFIG.filterUnSupportedViews
		return !unSupportedViews.includes(this.args.modelView?.id);
	}

	get showFiltersSection() {
		return this.showSidebar && this.isFilterSupportedView && !this.isSearchServiceDown;
	}

	get showFilterToggleBtn() {
		return !this.isInitDataLoading && this.isFilterSupportedView && !this.isSearchServiceDown;
	}

	get isNotSpamAndTrashFilter() {
		let views = ['spam', 'deleted'];
		let result = views.includes(this.args.modelView?.id);
		return !result;
	}

	get currentViewTicketIds(){
		return this.model.map((ticket) => ticket.id);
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

	get showRequestedByMeBanner() {
		const hasValidScope = this.currentUser.hasScopes(
			[AGENT_SCOPES.assignedTickets, AGENT_SCOPES.groupTickets, AGENT_SCOPES.aclGroupTickets]
		);

		return this.args.modelView?.id === 'requested_by_me' && hasValidScope;
	}

	get confirmModalActionHash() {
		return CONFIRMATION_MODAL_CONFIGS[this.confirmModalActionName];
	}

	get isTotalRecordLimitExceeded() {
		return this.applySortFilterEnhancementsForTheView && this.actualTotalRecordCount > this.totalRecordLimit;
	}

	get showRestrictedLimitBanner() {
		const totalRecords = this.meta?.count || 0;
		const totalPages = Math.ceil(totalRecords / this.perPage);

		return !this.hasViewSpecificBanners && this.isTotalRecordLimitExceeded && this.page === totalPages;
	}

	get hasViewSpecificBanners() {
		return !this.isNotSpamAndTrashFilter || this.showRequestedByMeBanner || this.isArchivedView
	}

	get enableBanner() {
		return this.hasViewSpecificBanners || this.showRestrictedLimitBanner || this.isSearchServiceDown;
	}

	get showWarningInfoBanner() {
		if(this.isInitDataLoading) return false;

		return this.isSearchServiceDown || this.showRestrictedLimitBanner || this.isSpamFilter || this.isTrashFilter;
	}

	get warningInfoBannerMessage() {
		if(this.isSearchServiceDown) return this.intl.t('fs.errors.search_service_down_banner');
		if(this.showRestrictedLimitBanner) return this.intl.t('fs.errors.ticket_page_limit_exceeded');
		if(this.isSpamFilter) return this.intl.t('fs.tickets.spam_banner');
		if(this.isTrashFilter) return this.intl.t('fs.tickets.trash_banner');
		return '';
	}

	// will be removed and added as before once erm for filter supported in Ticket's Im watching view goes live.
	get isTablePaddingRequired() {
		return this.isSpamFilter || this.isTrashFilter || this.isSearchServiceDown;
	}

	get supportPortalBanner() {
		return this.intl.t('fs.tickets.requested_by_me_banner', { support_tickets: this.urls.SUPPORT_TICKET });
	}

	get isMoveDisabled() {
		return !this.currentUser.hasAbility('move_tickets');
	}

	get isMultiWorkspaceMode(){
		return this.currentAccount.isMultiWorkspaceMode;
	}

	@computed('args.modelView')
	get workspaceId(){
		if(this.isMultiWorkspaceMode) {
			if(this.args.modelView?.advancedQueryHash) {
				const workspaceId = this.args.modelView?.advancedQueryHash?.all?.find(obj => obj.condition === 'workspace_id')?.value;
				return +getProcessedWorkspaceId(workspaceId, this.currentAccount, this.module);
			}
			const workspaceId = this.args.modelView?.queryHash?.find(obj => obj['condition'] === 'workspace_id')?.value;
			return +getProcessedWorkspaceId(workspaceId, this.currentAccount, this.module);
		}
		return false;
	}

	/**
	 * Returns the workspace IDs from the selected view when workspace multiSelect is enabled
	 * @returns {Array} - Array of workspace IDs or empty array if not applicable or no workspaces are selected
	 */
	get workspaceIdsInFilter() {
		if(this.isMultiWorkspaceMode && this.isWorkspaceMultiSelectEnabled) {
			let selectedViewType;
			// when advanced filter is applied, but not saved yet
			if(this.ticketsService.viewAdvancedQueryHash) {
				selectedViewType = FILTER_VIEW_TYPE.ADVANCED_FILTER;
			// when basic filter is applied, but not saved yet
			} else if(this.ticketsService.viewQueryHash) {
				selectedViewType = FILTER_VIEW_TYPE.BASIC_FILTER;
			// when no filter is applied, we get the saved view type
			} else {
				selectedViewType = this.args.modelView?.advancedQueryHash ? FILTER_VIEW_TYPE.ADVANCED_FILTER : FILTER_VIEW_TYPE.BASIC_FILTER;
			}
			return getWorkspaceIdsFromSelectedView(this.args.modelView, selectedViewType);
		}
		return this.workspaceId ? [this.workspaceId] : [];
	}

	// should support unwatch icon for custom filters creater on top of Tickets Im watching
	get isWatcherFilter(){
		if(this.isTicketsSharedWithMeFilter){
			return false;
		}

		let hasWatcherInFilter = false;
			if(this.args.modelView?.advancedQueryHash) {
				hasWatcherInFilter = !!this.args.modelView?.advancedQueryHash?.all?.some(obj => obj.condition === 'watcher_ids');
			}
			else {
				hasWatcherInFilter = !!this.args.modelView?.queryHash?.some(query => query.condition === 'watcher_ids');
		}
		return this.isWatchFilter || hasWatcherInFilter;
	}

	get shouldRetryFetch() {
		return this.model?.length === 0 && !!this.args?.sampleDataLoaded && this.retryCount < LOAD_SAMPLE_DATA_MAX_RETRY_COUNT;
	}


	@extendForMSP(EXTENSION_TYPE.PARENT)
	get isShowExecuteBtn() {
		return this.currentUser.hasAbility('edit_ticket_properties');
	}

	get showAssignAgentUsingPolicy() {
		if(!this.currentAccount.hasFeature('route_iq')) {
			return false;
		}
		const policyEnabledWorkspaces = this.currentAccount.assignmentPolicyEnabledWorkspaces || [];
		const isGlobalOrNoWorkspace = this.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID || !this.workspaceId;
		const isPolicyEnabled = isGlobalOrNoWorkspace ? policyEnabledWorkspaces.length : policyEnabledWorkspaces.includes(this.workspaceId);
		return isPolicyEnabled;
	}

	constructor() {
		super(...arguments);

		this.clearFlagsIfAny();

		this.initTask.perform();

		// Prefill moduleFields service on load without fieldsbuilder - to get info on fields (priority,status DD etc)
		if (this.isMultiWorkspaceMode) {
			// fetch workspace specific fields based on filter data
			this.moduleFieldAPICallInstance = this.moduleFieldsService.fetchModuleFields.perform(MODULE_CONFIG.module, null, this.workspaceId);
			this.moduleFieldsService.setMostRecentWSData(MODULE_CONFIG.module, this.workspaceId, true);//Track the applied WS in moduleFieldsService for SW live reload logic
			// to filter agents and groups in formCallback
			if(this.workspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) // all workspaces is selected
				this.agentsGroupsService.selectedWorkspaceId = this.currentUser.userData.privileged_workspaces['manage_tickets'];
			else
				this.agentsGroupsService.selectedWorkspaceId = this.workspaceId;
		} else {
			this.moduleFieldAPICallInstance = this.moduleFieldsService.fetchModuleFields.perform(MODULE_CONFIG.module);
		}

		this.fetchAssociationEntitiesFormFields.perform();

		this.bindKeyboardShortcutsContext();

		// remove below code if details page developed
		this.resetLegacyShortcuts();

		// bind component updateHeaders to service callback for usage in reload necessary flow
		this.ticketsService.updateHeaders = this.updateHeaders;

		if(window.inlineManualTracking?.iswscreator) {
			// if 'workspace move (103573)' topic is in active, deactivate it and show 'workspace filter - ticket (103650)' topic
			reInitWorkspaceInlineManual(WORKSPACE_MOVE_TOPIC_ID);
		}
	}

	// Handled for ember pjax transitions on ticket list page
	// once ember details page developed it can be removed
	resetLegacyShortcuts() {
		window.jQuery?.(document).trigger("shortcuts:destroy");
		window.jQuery?.(document).trigger("shortcuts:invoke");
	}

	afterInit(headers) {
		/*** No headers received. Abort flow. Error toastr already displayed. ***/
		if (isPresent(headers)) {
			this.updateHeaders(headers);
			this.headerIncludes = extractHeaderIncludes(headers, ['stats', 'responder']);
		}
	}

	// Begin
	@task(function* () {
		if(this.args.modelView) {
			const tableHeadersCache = this.ticketsService.tableHeaders;
			const hasHeadersInLS = isPresent(tableHeadersCache) && tableHeadersCache.headers;
			const isCacheValidForCurrentWorkspace = !this.isMultiWorkspaceMode || tableHeadersCache?.workspaceId === this.workspaceId;

			if (hasHeadersInLS && isCacheValidForCurrentWorkspace) {
				this.store.pushPayload('ticketTableHeader', {
					ticket_table_headers: this.ticketsService.tableHeaders.headers
				});
				const headers = this.store.peekAll('ticket-table-header');
				this.afterInit(headers);
			} else {
				yield this.fetchHeaders.perform();
			}

			yield this.fetchModelContent.perform();
		}
	})
	initTask;

	// Get table headers
	@(task(function* (fetchTable) {
		if(this.isMultiWorkspaceMode){
			yield this.store.query('ticket-table-header', { workspace_id: this.workspaceId})
				.then((headers) => {
					this.clearFlagsIfAny();
					this.afterInit(headers);
					fetchTable && this.fetchModelContent.perform();
				}).catch(() => {
					this.flashMessages.danger(this.intl.t("fs.tickets.failure.table_headers_fetch"));
					return null;
				});
		}
		else{
			this.store.unloadAll('ticket-table-header');
			yield this.store.findAll('ticket-table-header')
				.then((headers) => {
					this.afterInit(headers);
				})
				.catch((/*e*/) => {
					this.flashMessages.danger(
						this.intl.t("fs.tickets.failure.table_headers_fetch")
					);
					return null;
				});
		}
	}).restartable())
	fetchHeaders;

	@(task(function* () {
		yield this.fetch.request(URLS.TICKET_ASSOCIATION_FIELDS)
		.then((results) => {
			this.associationEntitiesFormFields = results;
		})
		.catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		})
	}).restartable())
	fetchAssociationEntitiesFormFields;

	// Get tickets list
	@(task(function* () {
		try {
			// Prepare query params
			let queryParams = this.queryParams;

			// check if per_page matches the per_page_count preference or default, if not then redirect page with correct per_page
			const perPagePref = this.currentUser.perPageCount;
			if (perPagePref && !this.isSearchServiceDown) {
				if (queryParams?.per_page !== perPagePref) {
					this.setPerPageNav({ pageSize: perPagePref });
					return;
				}
			} else if (queryParams?.per_page !== TABLE_CONFIG.PER_PAGE) {
				this.setPerPageNav({ pageSize: TABLE_CONFIG.PER_PAGE });
				return;
			}

			if(queryParams?.order_by) {
				let orderTypeNotInHeader = false;
				if(this.applySortFilterEnhancementsForTheView) {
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

			if (this.applySortFilterEnhancementsForTheView) {
				//At any point only either filter type will be present in queryParams
				if(this.advancedQueryHashForFilterIndex) {
					queryParams['advanced_query_hash'] = FieldUtils.processAdvancedQueryHashForAPI(this.advancedQueryHashForFilterIndex, this.moment, getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`]), false, this.module)
					queryParams['query_hash'] = null;
				} else if(this.queryHashForFilterIndex){
					queryParams['query_hash'] = FieldUtils.processQueryHashForAPI(this.queryHashForFilterIndex, this.moment, getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`]), false, this.module)
					queryParams['advanced_query_hash'] = null;
				}
			} else {
				queryParams['query_hash'] = FieldUtils.processQueryHashForAPI(this.queryHashForFilterIndex, this.moment, getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`]), false, this.module)
			}

			if (this.page > 1 || this.queryParams.query_hash !== null || (this.applySortFilterEnhancementsForTheView && this.queryParams.advanced_query_hash !== null)) {
				queryParams['cache'] = true;
			}
			
		// Get data
		let model = null;
		
		if (this.isSearchServiceDown) {
			model = yield this.fetchFallbackModel();
		} else {
			model = yield this.fetchModel(queryParams);
			
			// Check for search service down (206 response with search_error)
			if (model?.meta?.search_error) {
				this.handleSearchServiceDown(model);
				return; // Early return to trigger redirect
			}
		}

			// Update model
			this.model = model.toArray();

			// Retrying fetching tickets data as there can be a delay of ~7s to load data from DB to search service
			if(this.shouldRetryFetch) {
				setTimeout(() => {
					this.fetchModelContent.perform();
				}, getEnvValue({ prod: 2000, test: 100 }));
				this.retryCount++;
			}

			// Meta data
			this.highlightedRow = this.model?.[0];

			this.archiveTicketAfter = model?.meta?.archive_ticket_after;

			/*
			* With ticket filter enhancements,
			*   ^ we will get 'count' in index API call (no need to make only=count call like before)
			*   ^ If search service is down, we will redirect to default view and fallback to db query,
			*     hence we wont have count in the index API result -> need to resort to only=count call like before
			*/
			if(this.applySortFilterEnhancementsForTheView && !this.isSearchServiceDown) {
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
			}
			else {
				this.hasNext = model?.meta?.has_next;
				// Get count
				this.handleCount.perform(model);
			}

			// Auto refresh related setup
			this.resetAutoUpdateIcon(); // Resetting auto refresh icon on each row
			this.ticketAutoRefresh.currentTickets(this.currentViewTicketIds); // Updating ticket ids of current view for spam and deleted views

			if(this.moveFocusToTableAfterDataLoad) {
				run.next(() => {
					this.bringFocusToTable();
					this.moveFocusToTableAfterDataLoad = false;
				});
			}

			// unload conversations on model content update
			this.unloadConversations();
		} catch(e) {
			const error = e?.errors?.[0];

			if (error?.detail?.field === 'search_service' && error?.detail?.code == 'page_limit_exceeded') {
				this.flashMessages.danger(this.intl.t('fs.errors.ticket_page_limit_exceeded'));
				const actualPageCount = Math.ceil(10000 / this.perPage);
				if (this.page !== 1) { // re-route to the last valid page
					this.setPageNav({ page: actualPageCount || 1 });
				}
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
			[MODULE_CONFIG.apiViewIdKey]: MODULE_CONFIG.defaultView
		};

		// Add workspace_id if in multi-workspace mode
		if(this.isMultiWorkspaceMode) {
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
		
		// Redirect to default view (new_and_my_open) with error message
		this.redirectToDefaultViewOnError(this.intl.t('fs.errors.service_down'), true);
	}

	@(task(function* (model) {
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
	@(task(function* (view) {
		let params = {
				only: 'count',
				[MODULE_CONFIG.apiViewIdKey]: view,
				query_hash: FieldUtils.processQueryHashForAPI(this.queryHashForFilterIndex, this.moment, getCustomDateFields(this.moduleFieldsService[`${this.module}FormFieldNames`]), false, this.module)
			};

		if(this.isMultiWorkspaceMode) {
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

	redirectToDefaultViewOnError(flashErrorMessage, isSearchServiceDown = false) {
		this.flashMessages.danger(flashErrorMessage);
		this.resetParamsFromStorage();//Clear any query params that might require search service

		run.later(() => {
			const queryParams = isSearchServiceDown ? { 'per_page': TABLE_CONFIG.PER_PAGE } : {};
			const modelId = { id: MODULE_CONFIG.defaultView };

			this.updateIndexPage(queryParams, modelId);
		}, 500);
	}

	@(task(function* (tickets) {
		let ids = tickets.map(ticket => ticket.id);

		yield tickets[0].unwatch({ ids })
			.then(() => {
				if(ids.length === 1) {
					this.flashMessages.success(this.intl.t('fs.common.unwatch_entities_single_shortly', {
						count: ids.length,
						module: this.intl.moduleName(this.moduleConfig.module)
					}));
				} else {
					this.flashMessages.success(this.intl.t('fs.common.unwatch_entities_multiple_shortly', {
						count: ids.length,
						modules: this.intl.moduleName(this.moduleConfig.module, { plural: true })
					}));
				}

				this.fetchModelContent.perform();
			})
			.catch(() => {
				this.flashMessages.danger(this.intl.t(GENERIC_ERROR));
				return null;
			});

	}).drop())
	unWatchTickets;

	clearFlagsIfAny() {

		// When the created_by_field temp feature is enabled for first time, the table header cache should be cleared.
		// Setting createdByTempFlag to ensure one time execution
		if (this.hasCreatedByFieldFeature && !localStorage.getItem('createdByTempFlag')) {
			this.ticketsService.clearTableHeaders();
			localStorage.setItem('createdByTempFlag', true)
		}
		// When the created_by_field temp feature is disabled, the table header cache should be cleared and
		// createdByTempFlag should be removed
		if (!this.hasCreatedByFieldFeature && localStorage.getItem('createdByTempFlag')) {
			this.ticketsService.clearTableHeaders();
			localStorage.removeItem('createdByTempFlag')
		}
		// remove table headers LS value
		if(localStorage.getItem('clearModuleTableHeadersCache')) {
			this.ticketsService.clearTableHeaders();
		}
	}

	bindKeyboardShortcutsContext() {
		// Setting context for shortcuts service
		this.tpcrListShortcutsService.setModuleContext(this.modulePlural, {
			addNote: this.addNote,
			addTask: this.addTask,
			deleteEntity: this.deleteEntity,
			pickupEntity: this.pickupEntity,
			showHoverCard: this.showHoverCard
		});

		this.ticketListShortcutsService.context = {
			spamTicket: this.spamTicket,
			closeTicket: this.closeTicket,
			closeTicketWithoutNotification: this.closeTicketWithoutNotification,
			replyTicket: this.replyTicket,
			forwardTicket: this.forwardTicket,
			undoAction: this.restoreRecentTicket
		};
	}

	@action
	restoreRecentTicket() {
		if (this.ticketsService.restoreRecentTicket) {
			const ids = this.ticketsService.restoreRecentTicket?.();
			document.querySelector(`.flash-undo-action-${ids?.join?.('-')} .toaster__close`)?.click();
		}
	}

	// Actual navigation to details page
	navigateToTicketDetails(ticket, event, urlHashParam, openInNewTab, queryParamName) {

		// Ctrl in Windows / Cmd in Mac - key pressed by the user for new tab navigation
		if (event?.ctrlKey || event?.metaKey || openInNewTab) {
			openUrl("tickets", ticket.displayId, true);
		} else {
			if(urlHashParam) {
				if(Array.isArray(urlHashParam) && Array.isArray(queryParamName)) {
					let params = Object.fromEntries(queryParamName.map((key, index) => [key, urlHashParam[index]]));
					this.router.transitionTo('tickets.show.index', ticket.displayId, {
						queryParams: params
					});
				} else {
					queryParamName = queryParamName ?? 'editor'
					this.router.transitionTo('tickets.show.index', ticket.displayId, {
						queryParams: { [queryParamName]: urlHashParam }
					});
				}
			} else {
				this.router.transitionTo('tickets.show.index', ticket.displayId);
			}
		}

	}

	// Removing row specific refresh icon
	resetAutoUpdateIcon(){
		if (!isEmpty(this.model)) {
			this.model.forEach((ticket) =>
				ticket.isAutoUpdated && set(ticket, 'isAutoUpdated', false)
			);

			// For resetting ticket update, create counts, hide auto refresh button
			this.ticketAutoRefresh.resetTickets();
		}
	}

	// transitionToRoute in controller with 'selectedView' with query params
	updateIndexPage(params = {}, view = null) {
		this.args?.updateIndexPage(params, view || this.args.modelView);
	}

	unloadConversations() {
		let conversations = this.store.peekAll('conversation');
		conversations.forEach(conversation => {
			this.store.unloadRecord(conversation);
		});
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

	getHeaderAsPerView(headers, view) {
		this.columnCustomizer.closeColumnCustomizer();
		return (view === MODULE_CONFIG.archivedView) ? headers.filter(h => h.default && !TABLE_CONFIG.ARCHIVED_VIEW_HIDDEN_COLUMNS.includes(h.name)) : headers;
	}

	@action
	updateHeaders(headers) {
		this.headers = this.getHeaderAsPerView(headers, this.args.modelView?.id);

		this.headerIncludes = extractHeaderIncludes(headers, ['stats', 'responder']);

		// Cache headers in localStorage in the API format
		const tableHeaders = {
			headers: headers.toArray().map(header => {
				header = transformHeaderToAPIFormat(header);
				header.id = header.name;
				return header;
			})
		};

		if (this.isMultiWorkspaceMode) {
			tableHeaders.workspaceId = this.workspaceId;
		}

		this.ticketsService.tableHeaders = tableHeaders;

	}

	// Check and navigate to details page only every subject cell click
	@action
	rowClickCallback(ticket, event) {
		let isHoverCardContent = event.target.closest('.subject-card-content');
		// if subject card wrapper is click go to details page
		if(event.target.classList.contains('subject-card-wrapper') && !isHoverCardContent) {
			this.navigateToTicketDetails(ticket, event);
		}
		return false;
	}

	@action
	onTableInsert() {}

	@action
	onTableDestroy() {
		this.unloadConversations();
	}

	@action
	goToView(view, e) {
		e.preventDefault();
		this.args.modelView.rollbackAttributes();
		this.listPageCallback('reset', { id: view });
	}

	@action
	bringFocusToTable(){
		document.querySelector(this.elementToFocusAfterTableRefresh)?.focus();//move the focus to the start of the table after data change
	}

	@action
	onFilterToggleInsert() {
		const filterToggleEl = document.querySelector('#view-query-form-trigger');
		hookDynamicBannerBasedCalc(filterToggleEl);
	}

	@action
	toggleSidebar() {
		this.showSidebar = !this.showSidebar;
		this.ticketsService.viewQueryFormPref = this.showSidebar;
		this.viewQueryFormPref = this.showSidebar;

		// reset drag handlers when there is a toggle
		window.dispatchEvent(new Event('table-adjust'));
	}

	@action
	setPageNav({ page }) { // page: updated page number
		this.ticketsService.pageParamsPref = { ...(this.ticketsService?.pageParamsPref || {}), page};

		this.resetAutoUpdateIcon();
		this.updateIndexPage({ ...this.queryParams, page });
		this.moveFocusToTableAfterDataLoad = true;
	}

	@action
	setPerPageNav({ pageSize }) { // pageSize: updated page size
		// Always reset page to 1 on per page change
		this.ticketsService.pageParamsPref = { ...(this.ticketsService?.pageParamsPref || {}), page: 1, per_page: pageSize };

		this.resetAutoUpdateIcon();
		this.updateIndexPage({ ...this.queryParams, page: 1, per_page: pageSize });
		this.moveFocusToTableAfterDataLoad = true;
	}

	setSortOrder({ dir, sortBy }) {
		this.ticketsService.pageParamsPref = { ...(this.ticketsService?.pageParamsPref || {}), order_by: sortBy, order_type: dir };

		this.updateIndexPage({
			...this.queryParams,
			page: 1,
			order_by: sortBy,
			order_type: dir,
		});
	}

	@action
	sortPaginate({ page, dir, sortBy }) {
		this.ticketsService.pageParamsPref = { ...(this.ticketsService?.pageParamsPref || {}), order_by: sortBy, order_type: dir };

		this.updateIndexPage({
			...this.queryParams,
			page, // retain the same page on sort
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
			this.headerIncludes = extractHeaderIncludes(updatedHeaders, ['stats', 'responder']);

			// For resetting ticket update, create counts, hide auto refresh button
			this.ticketAutoRefresh.resetTickets();

			// reload table content
			await this.fetchModelContent.perform();
		}
	}

	@action
	queryFormCallback(queryHash, fromAdvancedViewQueryComp) {
		// update queryHash in localStorage/sessionStorage

		if(this.applySortFilterEnhancementsForTheView) {
			if(fromAdvancedViewQueryComp) {
				this.ticketsService.viewAdvancedQueryHash = jsonStringify(queryHash);
				this.ticketsService.viewQueryHash = null;
			} else {
				this.ticketsService.viewQueryHash = jsonStringify(queryHash);
				this.ticketsService.viewAdvancedQueryHash = null;
			}
		} else {
			this.ticketsService.viewQueryHash = jsonStringify(queryHash);
		}

		// When view is applied
		// Always reset page to 1 on query change
		this.updateIndexPage({ ...this.queryParams, page: 1 });
		this.moveFocusToTableAfterDataLoad = true;
		this.ticketsService.pageParamsPref = { ...(this.ticketsService?.pageParamsPref || {}), page: 1 };

		// Updating filter values in Ticket Auto refresh
		this.ticketAutoRefresh.updateFilters(this.args.modelView, this.applySortFilterEnhancementsForTheView);
	}

	// Handling auto refresh button click event
	@action
	async onAutoRefreshReload(){
		// reload table content
		await this.fetchModelContent.perform();
	}

	// To set refresh icon on updated ticket row
	@action
	onTicketAutoUpdated(ticketIds){
		document.getElementById('refresh-notification-btn')?.focus();
		this.model.forEach(function(ticket){
			let isAutoUpdateRow = ticketIds.includes(ticket.id);
			isAutoUpdateRow && set(ticket, 'isAutoUpdated', true);
		});
	}

	@action
	filtersListCallback() {
		this.filtersListLoaded = true;
	}

	resetParamsFromStorage() {
		this.ticketsService.clearViewQueryHash();
		this.ticketsService.clearPageParams();
		this.ticketsService.clearViewSelected();
	}

	@action
	async listPageCallback(type, view = null) {
		this.args?.resetViewQueryParams();
		this.resetParamsFromStorage();

		this.headers = this.getHeaderAsPerView(this.store.peekAll('ticket-table-header'), view?.id);

		if (type === 'new') {
			// when a view is created, update sessionstorage with created view id
			this.ticketsService.viewSelected = view.id;
			this.updateIndexPage({}, view);
		} else if (type === 'delete') {
			this.updateIndexPage({}, { id: MODULE_CONFIG.defaultView });
		} else if(type === 'update' || type === 'cancel') {
			this.ticketsService.viewSelected = this.args.modelView.id;
			this.updateIndexPage({}, this.args.modelView);
		} else if(type === 'redirect') {
			this.flashMessages.danger(this.intl.t('fs.errors.generic_error'));
			const unKnownRecord = this.store.peekRecord(MODULE_CONFIG.moduleViewModel, view.id);
			if(unKnownRecord) this.store.unloadRecord(unKnownRecord);
			AllyUtils.announceInLiveRegion('#live-region-table-content', this.intl.t('fs.common.module_views.ally_labels.default_view_loading'));
			this.updateIndexPage({}, { id: MODULE_CONFIG.defaultView });
		} else if(type === 'reset') {
			if(this.isSearchServiceDown) {//Try to hit search service again while moving to a diff view
				this.isSearchServiceDown = false;
				this.fallbackDbModel = null;
			}
			this.updateIndexPage({}, { id: view.id });
		}
		// Resetting Autorefresh icon on each row
		this.resetAutoUpdateIcon();
		// Updating filter values in Ticket Auto refresh
		this.ticketAutoRefresh.updateFilters(this.args.modelView, this.applySortFilterEnhancementsForTheView);
	}

	@action // Did-update hook callback
	async onViewChange() {
		if(this.isMultiWorkspaceMode){
			let LSHeadersWSId = null;
			const tableHeadersCache = this.ticketsService.tableHeaders;
			if(isPresent(tableHeadersCache)) {
				LSHeadersWSId = tableHeadersCache.workspaceId;
			}

			if(LSHeadersWSId === this.workspaceId) // workspace headers are already fetched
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
		this.ticketsService.tableColumnWidthPref = {
			...this.ticketsService.tableColumnWidthPref,
			...{ [resizedColumn.name]: resizedColumn.width }
		};
	}

	@action
	openBulkFailedTicketsModal(){
		this.updateModal("bulkActionsFailedTicketsModal", true);
	}

	// Dynamic params: bulkActionsFailedTicketsModal,bulkActionsModal,bulkFailedItemsInfo,bulkSelectedItems,
	@action
	updateModal(...params) { // [attr, value]
		set(this, params[0], params[1]);
	}

	@action
	setChildReference(component, childReference) {
		this.childReferences[component] = childReference;
	}

	@action
	getSearchEntities(selectedRows) {
		let hasSameRequester = new Set();
		selectedRows.forEach(row => hasSameRequester.add(row.requesterId));

		// for ally reasons commented for now
		// if all the selected rows have same requester open the merge tickets modal with request name being searched
		// if(hasSameRequester.size === 1) {
		// 	this.mergeSearchEntities[0].searchTerm = selectedRows[0].requester.name;
		// } else {
		// 	delete this.mergeSearchEntities[0].searchTerm;
		// }

		return this.mergeSearchEntities;
	}

	/**
	 * canMoveWorkspace is used in MSP mode where it will check based on the selected workspace
	 * and will return true if all are in default clients else it will return false.
	 * Here in ITSM we dont have to have that check and hence we are returning ig its multi workspace mode
	 */
	@action
	canMoveWorkspace() {
		return this.isMultiWorkspaceMode;
	}

	@action
	mergeSuccessCallback() {
		getOwner(this).lookup("route:tickets.view.show").refresh();
	}

	@action
	async moveWorkspaceSuccessCallback() {
		await this.fetchModelContent.perform();
	}

	@action
	toggleShowActionConfirmationForStatusIncident(actionName, bulkActionContext) {
		this.confirmModalActionName = actionName;
		this.showActionConfirmation = true;
		this.bulkActions = bulkActionContext
	}

	@action
	async confirmQuickAction() {
		switch(this.confirmModalActionName) {
			case DELETE_STATUS_INCIDENT_TICKET:
				this.bulkActions.bulkDeleteAction();
				break;
			case SPAM_STATUS_INCIDENT_TICKET:
			case SPAM_WITH_STATUS_INCIDENT_TICKET:
				this.bulkActions.bulkSpamAction();
				break;
		}
		this.showActionConfirmation = false;
	}

	@action
	async onBulkActionSuccessCallback(options) {
		if (options?.restoreAction) {
			this.ticketsService.restoreRecentTicket = () => {
				const ids = options?.restoreAction?.();
				this.ticketsService.restoreRecentTicket = null;
				return ids
			}
		}
		await this.fetchModelContent.perform();
	}

	/**
	 * TicketList shortcut functionality
	 */
	@action
	showHoverCard() {
		const highlightedRow = document.querySelector('tr.highlight-marker .subject-card-wrapper');
		const hoverCard = highlightedRow.querySelector('.subject-card-content');

		const highlightedRowTarget = highlightedRow.querySelector('.ember-tooltip-target');
		const isExistingCardOpen = this.ticketsService.subjectCellCardComponentRef?.tooltipAttr.target === highlightedRowTarget;

		if (this.ticketsService.subjectCellCardComponentRef && !isExistingCardOpen) {
			this.ticketsService.subjectCellCardComponentRef.showTooltip = false;
		}

		if(!isExistingCardOpen && highlightedRow && !hoverCard || !hoverCard?.classList?.contains('ember-tooltip-show')) {
			// prevent multiple card from getting shown
			document.querySelectorAll('.handle-subject-hover-card').forEach(row => {
				if(highlightedRow !== row.parentElement) {
					row.dispatchEvent(new Event('focusout'));
				}
			});
			highlightedRow.querySelector('.handle-subject-hover-card').focus();
		}
		event.preventDefault();
	}

	@action
	spamTicket() {
		if(this.isNotSpamAndTrashFilter && this.highlightedRow.isEditable) {
			this.childReferences.spam?.spamAction?.perform();
		}
	}

	@action
	closeTicket() {
		if (this.isNotSpamAndTrashFilter && this.highlightedRow.isEditable) {
			this.childReferences.close?.closeAction?.perform();
		}
	}

	@action
	closeTicketWithoutNotification() {
		if (this.isNotSpamAndTrashFilter && this.highlightedRow.isEditable) {
			this.childReferences.close?.closeAction?.perform({ disableNotification: true });
		}
	}

	@action
	replyTicket() {
		this.canApplyShortcutOnRow && this.navigateToTicketDetails(this.highlightedRow, null, 'reply');
	 }

	@action
	forwardTicket() {
		this.canApplyShortcutOnRow && this.navigateToTicketDetails(this.highlightedRow, null, 'forward');
	 }

	/**
	 * CommonShortcuts Functionality in tickets module
	 */

	@action
	addNote() {
		this.canApplyShortcutOnRow && this.navigateToTicketDetails(this.highlightedRow, null, 'add_note');
	}

	@action
	addTask() {
		this.canApplyShortcutOnRow && this.navigateToTicketDetails(this.highlightedRow, null, ['tasks', 'list'], false, ['current_tab', 'source_page']);
	}

	@action
	deleteEntity() {
		if(this.currentUser.hasAbility('delete_ticket') && this.isNotSpamAndTrashFilter) {
			this.childReferences.delete?.deleteAction?.perform();
		}
	}

	@action
	pickupEntity(isFromPickUpToolbarBtn) {
		if (this.currentUser.hasAbility('edit_ticket_properties') && (isFromPickUpToolbarBtn || this.highlightedRow.isEditable)) {
			let group = { id: null, name: null };
			let agent = { id: null, name: null };

			const isPickupAction = true;
			const isPickupFromShortCut = !isFromPickUpToolbarBtn;
			this.childReferences.assignTo?.updateSelectedGroupAgent?.perform(group, agent, null, null, isPickupAction, isPickupFromShortCut);
		}
	}

	@action
	openDetailsPage(item) {
		this.navigateToTicketDetails(item, null, null, true);
	}

	/**
	 * `keyboardShortcutHandler` method used to do respective things input from the ember-table-wrapper component
	 *
	 * @param {*} rows rows which are selected or highlighted
	 * @param {*} rowAction based on the rowAction, respective function should be done. eg. prev, next etc..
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
				this.router.transitionTo('tickets.show.index', rows.displayId);
				break;

			case 'highlight':
				this.highlightedRow = rows; // singular
				this.currentRowCallback(); // to hide hover card if already present
				break;

			default:
				this.selectedRows = rows; // plural
		}
	}

	willDestroy() {
		super.willDestroy(...arguments);

		this.tpcrListShortcutsService.resetModuleContext(this.modulePlural);
		this.ticketListShortcutsService.disable();

		// remove below code if details page developed
		this.resetLegacyShortcuts();
  }
}
