import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { DEFAULT_QUERY_PARAM_VALUES } from 'freshservice/constants/assets/asset-list-view';
import { TABLE_CONFIG } from 'freshservice/constants/assets/asset-table-config';
import { TABLE_CONFIG as DEFAULT_TABLE_CONFIG } from 'freshservice/constants/module-table';
import { tableHeadersBuilder } from 'freshservice/utils/ember-table-utils';
import { or, reads } from 'macro-decorators';
import { openUrlInPjax, safeJsonParse } from 'freshservice/utils/common';
import { CLOUD_COMPUTE_RESOURCE_URL } from 'freshservice/constants/assets/asset-list-view';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class ModuleItamCommonAssetTable extends Component {
    @service('assets') assetsService;
    @service store;
    @service columnCustomizer;
    @service currentUser;
    @service currentAccount;

    defaultParams = DEFAULT_QUERY_PARAM_VALUES;
    redirectToInventoryUrl = CLOUD_COMPUTE_RESOURCE_URL;

    // search related
    searchMinLength = TABLE_CONFIG.SEARCH_MIN_LEN;

    @reads('args.moduleConfig') moduleConfig;
    @reads('args.queryParams') queryParams;
    @reads('queryParams.order_by', DEFAULT_QUERY_PARAM_VALUES.order_by) sortBy;
    @reads('queryParams.order_type', DEFAULT_QUERY_PARAM_VALUES.order_type) sortDir;
    @or('args.searchTerm.length') isSearchApplied;
    @or('args.isTrashView', 'args.isDefaultView') isSearchVisible;
    @or('args.isTrashView', 'args.initialLoading', 'args.noAssetsSynced') hideFilterButton;
    @reads('args.isBulkOptsEnabled') isBulkOptionEnabled;
    

    get isBulkOptsEnabled() {
        return this.currentUser.hasAbility('manage_ci') && this.isBulkOptionEnabled;
    }

    get hasDeleteAccess() {
        return this.currentUser.hasAbility('delete_ci')
    }

    get hasAdvancedCloudHeirachyEnabled(){
        return this.currentAccount.hasTempFeature('advanced_cloud_hierarchy_migration') && !this.currentAccount.hasTempFeature('itam_cloud_compute_old') && !this.args.initialLoading && !this.args.isTrashView;
    }

    get workspaceId() {
		if(this.currentAccount.isMultiWorkspaceMode) {
            const queryParams = safeJsonParse(this.queryParams.query_hash) || [];
            const workspaceFilter = queryParams.find(obj => obj['condition'] === 'workspace_id');
            // If the selected filter value corresponds to "All Workspaces" (GLOBAL_WORKSPACE_DISPLAY_ID), return false. This ensures the export icon is shown regardless of privilege checks 
            return workspaceFilter ? (+workspaceFilter.value === GLOBAL_WORKSPACE_DISPLAY_ID ? false : +workspaceFilter.value) : false;
		}
		return false;
	}

    get canExportTicket() {
		return this.currentUser.hasAbility('export_ci', this.workspaceId);
	}

    get showExportButton() {
		return this.canExportTicket && this.args.assets?.length && !this.args.isTrashView;
	}

    get page() {
        return +this.queryParams.page || this.defaultParams.page;
    }

    get columns() {
        return tableHeadersBuilder({
            headers: this.args.tableHeaders,
            tableConfig: TABLE_CONFIG,
            checkboxColumn: this.isBulkOptsEnabled ?  DEFAULT_TABLE_CONFIG.DEFAULT_CHECKBOX_COLUMN : null,
            fixedColsDragHandleColumn: TABLE_CONFIG.FIXED_COLS_DRAG_HANDLE_COLUMN,
            service: this.assetsService
        });
    }

    /**
     * Disable the table options if the asset list length is 0 and the search is not applied
     */
    get disableTableOpts() {
        const hasAssets = this.args.assets?.length,
            hasSearch = this.args.searchTerm?.length;
        return !this.args.initialLoading && !hasAssets && !hasSearch && !this.args.isSearchQuery;
    }

    @action
    onHeaderColumnsResize(resizedColumn) {
        this.assetsService.tableColumnWidthPref = {
            ...this.assetsService.tableColumnWidthPref,
            ...{ [resizedColumn.name]: resizedColumn.width }
        };
    }

    @action
    updateHeaders(headers) {
        this.assetsService.tableHeaders = headers.map(header => ({
            ...header.serialize(),
            id: header.name,
            is_sortable: true
        }));
    }

    @action
    setPageNav({ page }) {
        this.assetsService.queryParams = { ...this.queryParams, page };
        this.args.updateIndexPage();
    }

    @action
    sortPaginate({ page, dir, sortBy }) {
        this.assetsService.queryParams = { ...this.queryParams, page, order_by: sortBy, order_type: dir };
        this.args.updateIndexPage();
    }

    @action
    onSearch({ refreshResults }) {
        refreshResults && this.args.refreshTable('reset');
    }

    @action
    columnCustomizerCallback({ headers }) {
        // If the sorted header is removed
        if (!headers.find(h => h.key === this.sortBy)) {
            this.assetsService.queryParams = { ...this.assetsService.queryParams, order_by : this.defaultParams.order_by };
            this.args.updateIndexPage();
        }
        this.updateHeaders(headers);
        this.columnCustomizer.closeColumnCustomizer();
    }
    
    @action
    goToView(viewId, e) {
        e.preventDefault();
        this.args.onViewChange(null, { id: viewId });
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
                this.page < this.args.meta?.total_pages && this.setPageNav({ page: this.page + 1 });
                break;

            case 'enter':
                rows.entityUrl && openUrlInPjax(rows.entityUrl);
                break;
        }
    }

    @action
    onTableDestroy() {
        this.store.unloadAll(`${this.moduleConfig.module}-table-header`);
    }
}