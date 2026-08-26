import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { reads, or, equal } from 'macro-decorators';
import { isArray } from '@ember/array';
import { run } from '@ember/runloop';
import { action, computed } from '@ember/object';
import { ASSET_FIELD_TYPE, ASSET_REF_MOD_MAP, DEFAULT_QUERY_PARAM_VALUES, FIELD_LABEL_MAP, QUERY_REQUEST_TYPE, SEARCH_SORTABLE_FIELDS } from 'freshservice/constants/assets/asset-list-view';
import { COLUMN_CUSTOMIZER } from 'freshservice/constants/module-view';
import { ASSET_FIELD_ID_MAP, DEFAULT_TABLE_HEADERS, RESTRICTED_FIELDS, TABLE_CONFIG } from 'freshservice/constants/assets/asset-table-config';
import translatePaths from 'freshservice/utils/translate-path-value';
import { deepCloneNestedObject, jsonStringify, safeJsonParse } from 'freshservice/utils/common';
import { FILTER_FIELD_MAP, QUERY_API_FIELD_MAP, isCustomLookupField } from 'freshservice/constants/assets/asset-filter-view';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class ModuleItamCommonAssetListView extends Component {
    @service('assets') assetsService;
    @service intl;
    @service store;
    @service router;
    @service currentUser;
    @service currentAccount;
    @service moment;
    @service columnCustomizer;
    @service moduleFields;

    @tracked isFilterVisible = this.assetsService.viewQueryFormPref || false;
    @tracked meta;
    @tracked assets;
    @tracked searchTerm = '';
    @tracked resetSearch = false;
    @tracked currentModuleView;
    @tracked triggerFormSchemaRefresh = false;
    @tracked reloadingFilterFields = false;

    @reads('args.assetRefId') assetRefId;
    @reads('args.moduleConfig') moduleConfig;
    @reads('args.moduleConfig.module') module;
    @or('args.moduleConfig.rootModule', 'args.moduleConfig.module') rootModule;
    @equal('assetsService.requestTriggeredFor', 'search') isSearchQuery;

    tableHeaderName = `${this.module}-table-header`;
    exportModalActive = false;

    get isDefaultView() {
        return this.currentModuleView?.id === this.moduleConfig.defaultView;
    }
    get isTrashView() {
        return this.currentModuleView?.id === this.moduleConfig.deletedView;
    }

    @computed('fetchAssetData.lastPerformed.isFinished')
    get isDataLoading() {
        return !this.fetchAssetData.lastPerformed?.isFinished;
    }

    @computed('initTask.lastPerformed.isFinished')
    get initialLoading() {
        return !this.initTask.lastPerformed?.isFinished;
    }

    get queryParams() {
        return this.args.model.params || {...DEFAULT_QUERY_PARAM_VALUES};
    }

    get isFilterSupportedView() {
        return !this.moduleConfig.restrictedFilterViews.includes(this.assetsService.moduleView);
    }

    @computed('currentModuleView.queryHash')
    get isFilterApplied() {
        return 'queryHash' in this.currentModuleView.changedAttributes();
    }

    get noAssetsSynced() {
        const hasAssets = this.assets?.length;
        const hasSearch = this.searchTerm?.length;
        const isDefaultPage = +this.queryParams.page === 1;
        return (
            !this.initialLoading && !this.isDataLoading && this.isDefaultView && 
            !hasAssets && !hasSearch && isDefaultPage && !this.isFilterApplied && !this.isSearchQuery
        );
    }

    get tableHeaders() {
        return this.store.peekAll(this.tableHeaderName);
    }

    @computed('currentModuleView.queryHash')
    get assetTypeId() {
        return +this.currentModuleView?.queryHash?.find(obj => obj['condition'] === 'asset_type')?.value;
    }

    constructor() {
        super(...arguments);
        translatePaths(FIELD_LABEL_MAP, this.intl);
        this.initTask.perform();
    }

    @(task(function* () {
        this.currentModuleView = this.assetsService.getViews(this.assetsService.moduleView);
        if(this.queryParams.query_hash?.length) {
            this.currentModuleView.queryHash = safeJsonParse(this.queryParams.query_hash);
        }
        this.currentUser.setPreferredTableView(
            this.module, 
            this.assetsService.viewPreference?.view_preference || COLUMN_CUSTOMIZER.TABLE_VIEW_TYPES.table
        );
        yield this.fetchAssetTypeFields.perform(this.assetTypeId);
        this.fetchColumnHeaders();
        if(this.validateSortParams())
            yield this.fetchAssetData.perform();
    }).restartable()) initTask;

    /**
     * @description Fetching asset type fields for a given assetTypeId 
     */
    @(task(function* (assetTypeId, reloadColumnHeaders = false) {
        let formFields = yield this.assetsService.fetchAssetTypeFields.perform(
            this.rootModule,
            this.assetRefId, 
            assetTypeId || this.assetTypeId
        );
        const formFieldName = `${this.rootModule}-form-field`;
        run(() => {
            this.moduleFields.setFormFields([], this.rootModule);
            this.store.unloadAll(formFieldName);
        });
        this.store.pushPayload({ [formFieldName] : formFields });
        formFields = this.store.peekAll(formFieldName);
        this.moduleFields.onFetchFieldsSuccess(formFields, this.rootModule, []);
        this.triggerFormSchemaRefresh = !this.triggerFormSchemaRefresh;
        reloadColumnHeaders && this.fetchColumnHeaders(true);
        this.reloadingFilterFields = false;
    }).restartable()) fetchAssetTypeFields;

    /**
     * @description Fetch the asset data based on the query params, filter and search value and 
     * feed it to asset-table component
     */
    @(task(function* () {
        const payload = {
            order_by: this.queryParams.order_by,
            order_type: this.queryParams.order_type,
            page: this.queryParams.page
        }, 
        modelName = ( this.assetRefId ? ASSET_REF_MOD_MAP[this.assetRefId] : this.moduleConfig.module ),
        isSearchReq = this.assetsService.requestTriggeredFor === QUERY_REQUEST_TYPE.search;

        // If search is applied then only certain fields are sortable
        // If search is cleared then mark all the fields as sortable
        let paramsUpdated = false;
        this.tableHeaders.forEach(field => {
            if (field.isSortRestricted) return
            field.isSortable = isSearchReq && this.searchTerm?.length ? SEARCH_SORTABLE_FIELDS.has(field.name) : true;
            if(this.queryParams?.order_by === field.key && !field.isSortable) {
                const queryParams = this.assetsService.queryParams;
                this.assetsService.queryParams = {
                    ...queryParams,
                    order_by: DEFAULT_QUERY_PARAM_VALUES.order_by,
                    order_type: DEFAULT_QUERY_PARAM_VALUES.order_type
                }
                paramsUpdated = true;
            }
        });
        if(paramsUpdated){
            this.args.updateIndexPage();
            return;
        }

        this.assetsService.queryParams = this.queryParams;
        if (isSearchReq && this.searchTerm?.length) {
            payload.search = this.searchTerm;
        } else {
            this.searchTerm = '';
            this.resetSearch = true;
            this.isFilterSupportedView && this.updateSerializedQueryHash(payload);
        }
        if(!this.isFilterSupportedView && this.currentModuleView?.id) {
            payload.filter_name = this.currentModuleView.id;
        }
        const results = yield this.store.query(modelName, payload).catch(this.assetsService.showFailureToast);
        this.assets = results?.toArray() || [];
        if (this.assets?.length > 0) {
            // if the page query param is modified or if the results are empty 
            // since we are displaying pagination based on count
            this.meta = { count: results?.meta.total_items || 0, ...results?.meta };
        } else {
            this.meta = { count : 0 };
        }
	}).restartable()) fetchAssetData;
    
    /**
     * @description Transform the query hash, conditions and values for backend compatibility
     */
    @action
    updateSerializedQueryHash(payload) {
        if (this.currentModuleView.queryHash?.length && isArray(this.currentModuleView.queryHash)) {
            let queryHash = [];
            // If the values are default 
            const defaultCondVal = {
                workspace_id: GLOBAL_WORKSPACE_DISPLAY_ID,
                ci_type_id: -1
            };
            const allFields = this.moduleFields.get(`${this.rootModule}FormFields`);
            const customFields = allFields.filter(field => !field.defaultField);

            const filterInputFormAttributes = this.assetsService.filterInputFormAttributes;
            this.currentModuleView.queryHash.forEach((hash) => {
                hash = deepCloneNestedObject(hash);
                hash.condition = QUERY_API_FIELD_MAP[hash.condition] || hash.condition;
                const isDefaultValue = defaultCondVal[hash.condition] && +hash.value === defaultCondVal[hash.condition];
                const isInputOperatorHash = filterInputFormAttributes.has(hash.condition.replace('_operator', '')) && hash.condition.endsWith('_operator');
                // Excluding hash conditions that are default(-1) or that contains hash operator its consumed as operator for input field in L:178
                if (isInputOperatorHash || isDefaultValue) {
                    return;
                } else if (hash.condition === 'user_id') {
                    hash.value = hash.value?.map(v => v.id?.toString());
                } else if (filterInputFormAttributes.has(hash.condition)) {
                    hash.operator = this.currentModuleView.queryHash.find(h => h.condition === `${hash.condition}_operator`)?.value;
                } else if (hash.value?.from && hash.value?.to) {
                    const fromDate = this.moment.moment(hash.value.from).locale('en').format('MMM DD, yy');
                    const toDate = this.moment.moment(hash.value.to).locale('en').format('MMM DD, yy');
                    hash.value = `${fromDate} - ${toDate}`;
                } else if (hash.condition === 'department_id' && this.currentAccount.hasFeature('department_search')) {
                    hash.value = hash.value?.map(v => v.id?.toString());
                } else {
                    const isCustomField = customFields.find(field => field.name === hash.condition);
                    if(isCustomField && isCustomField.fieldType === 'custom_lookup') {
                        hash.value = hash.value?.map(v => v.id?.toString());
                    }
                }
                // For Date Field Option None is selected then value will contain 0, reverting it to -1, also checking if the inputType is not number
                if(hash.value === '0' && !filterInputFormAttributes.has(hash.condition))
                    hash.value = '-1';
                queryHash.push(hash);
            });
            payload.query_hash = jsonStringify(queryHash);
        }
    }
            
    /**
     * @description On initial component load we will push the default column headers to the store
     */
    getDefaultHeadersForAssetType() {
        if ( this.tableHeaders.length ) {
            return this.tableHeaders.map(h => h.serialize());
        } else {
            const rootAsset = this.assetsService.getAssetByAssetRefId(this.assetRefId);
            const hasSelectedColumn = this.assetsService.tableHeaders?.find(h => h.selected);
            return hasSelectedColumn ? this.assetsService.tableHeaders : DEFAULT_TABLE_HEADERS(this.intl, this.assetRefId, rootAsset);
        }
    }

    /**
     * @description Fetch the default column headers from asset-table-config and merge it with asset-type-fields API response
     */
    @action
    fetchColumnHeaders(reload = false) {
        if(reload) run(() => this.store.unloadAll(this.tableHeaderName));
        const storeHeaders = this.getDefaultHeadersForAssetType(), 
        headerList = [], 
        headerMap = storeHeaders.reduce((header, obj, i) => {
            // storing index from 1 since we have a condition based on val
            header.set(obj.name, i);
            return header;
        }, new Map());
        
        let position = headerMap.size, assetTypeId = this.assetTypeId;

        const updateOrAddToHeaders = (field) => {
            if (!headerMap.has(field.name)) {
                headerList.push(field);
            } else {
                const hIndex = headerMap.get(field.name);
                headerList.push({
                    ...field,
                    fixed: storeHeaders[hIndex].fixed,
                    frozen: storeHeaders[hIndex].frozen,
                    position: storeHeaders[hIndex].position,
                    selected: storeHeaders[hIndex].selected,
                });
            }
        }

        if(!assetTypeId || +assetTypeId === -1)
            assetTypeId = +this.assetsService.getAssetByAssetRefId(this.args.assetRefId)?.id;

        this.assetsService.getAssetTypeFieldsById(assetTypeId).forEach( (category, i) => {
            category.fields.forEach(field => {
                field = Object.assign({}, field);
                // Check if the field is restricted
                if (RESTRICTED_FIELDS.has(field.name)) {
                    return;
                }

                position++;
                
                // to be consistent between filter and table
                const fieldNameAlias = FILTER_FIELD_MAP[field.name] || field.name;
                
                // If the category is general / assignment and if the field ends with _id we rename it as _name
                field.default = [ASSET_FIELD_TYPE.GENERAL, ASSET_FIELD_TYPE.ASSIGNMENT].includes(i);
                if (field.default && field.name.endsWith('_id')) {
                    field.name = ASSET_FIELD_ID_MAP[field.name] || field.name.replace('_id', '_name');
                }

                // If its a date only field, we will may the field_type as custom_date
                if (field.field_type === 'date_only') {
                    field.field_type = 'custom_date';
                    field.date_only = true;
                }

                const isTypeField = i >= ASSET_FIELD_TYPE.TYPE_FIELD;
                let fieldValuePath = field.name;
                if(isTypeField) {
                    fieldValuePath = `type_fields.${field.name}${isCustomLookupField(field) ? '.value' : ''}`;
                }

                Object.assign(field, {
                    id: field.name,
                    position,
                    field_type: TABLE_CONFIG.CELL_COMPONENTS_MAP[field.field_type] ? field.field_type : null, // setting unidenfied field_type to null for now 
                    key: fieldValuePath,
                    is_sort_restricted: TABLE_CONFIG.RESTRICT_HEADER_SORT[field.name] || TABLE_CONFIG.RESTRICT_HEADER_SORT[field.field_type],
                    is_sortable: TABLE_CONFIG.RESTRICT_HEADER_SORT[field.name] || TABLE_CONFIG.RESTRICT_HEADER_SORT[field.field_type] ? false : true,
                    label: FIELD_LABEL_MAP[fieldNameAlias] || field.label
                });
                
                updateOrAddToHeaders(field);

                // If nested field add the level fields
                if ( field.levels?.length ) {
                    field.levels.forEach(_field => {
                        position++;
                        updateOrAddToHeaders({
                            ..._field,
                            id: _field.name,
                            position,
                            is_sortable: true,
                            field_type: null,
                            key: `type_fields.${_field.name}`,
                        });
                    });
                }
            });
        });
        this.store.pushPayload(this.tableHeaderName, {
            [this.tableHeaderName]: headerList
        });
        // updating the localstorage
        this.assetsService.tableHeaders = this.tableHeaders.map(h => h.serialize());
    }

    /**
     * @description Validate the sort key queryparams, check if the order_by and order_type values are part of the column list
     * If the data is some garbage value then reset the data to default query param values. 
     */
    validateSortParams() {
        if(!this.assetsService.queryParams) return true
        let invalidParams = false, queryParams = this.assetsService.queryParams;
        const {order_by, order_type} = queryParams;

        if (order_by && !this.tableHeaders.find(c => c.key === order_by)) {
            queryParams.order_by = DEFAULT_QUERY_PARAM_VALUES.order_by;
            queryParams.order_type = DEFAULT_QUERY_PARAM_VALUES.order_type;
            invalidParams = true;
        }
        
        if (order_type && !Object.values(TABLE_CONFIG.SORT_DIRECTIONS).includes(order_type)) {
            queryParams.order_type = DEFAULT_QUERY_PARAM_VALUES.order_type;
            invalidParams = true;
        }

        if (invalidParams) {
            this.assetsService.queryParams = queryParams;
            this.args.updateIndexPage();
        }
        return !invalidParams;
    }

    /**
     * @description Utility function that is mostly called when the data needs to be refreshed
    */
    @action
    refreshTable(type = 'default') {
        if (type === 'reset') {
            const isPageChanged = !(+this.assetsService.queryParams.page === 1);
            this.assetsService.queryParams = {
                ...this.queryParams,
                page: 1
            };
            this.assetsService.requestTriggeredFor = QUERY_REQUEST_TYPE.search;
            // Toggle the filter if filter is applied and if search is done
            (this.isFilterApplied && (!this.searchTerm?.length || this.isFilterVisible)) && this.onFilterToggle();
            if(isPageChanged) {
                this.args.updateIndexPage();
                return;
            }
        }
        if(this.args.model?.view) this.currentModuleView = this.assetsService.getViews(this.args.model.view);
        if(this.validateSortParams()) this.fetchAssetData.perform();
    }
    
    /**
     * @description Called when view is updated via ViewList sidepane, on selection reset the query params 
     * @param { id : 'all' } refer constant -> ASSET_VIEW_CONFIGS
    */
    @action
    async onViewChange(type, view = null) {
        this.assetsService.moduleView = view.id;
        this.currentModuleView = this.assetsService.getViews(this.assetsService.moduleView);
        // reset search on view change
        this.searchTerm = '';
        this.resetSearch = true;
        this.assetsService.requestTriggeredFor = QUERY_REQUEST_TYPE.filter;
        this.args.resetViewQueryParams();
        this.args.updateIndexPage();
        this.reloadingFilterFields = true;
        this.fetchAssetTypeFields.perform(this.assetTypeId, true);
        this.columnCustomizer.closeColumnCustomizer();
    }

    @action
    onResetFilter(e) {
        e?.preventDefault();
        if (this.currentModuleView.queryHash && 'queryHash' in this.currentModuleView.changedAttributes()) {
            this.currentModuleView.rollbackAttributes();
            this.assetsService.queryHash = null;
            this.args.updateIndexPage();
        }
        this.reloadingFilterFields = true;
        this.fetchAssetTypeFields.perform(this.assetTypeId, true);
    }

    @action
    onFilterToggle() {
        this.isFilterVisible = !this.isFilterVisible;
        this.assetsService.viewQueryFormPref = this.isFilterVisible;
    }
}
