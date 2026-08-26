import Service, { inject as service } from '@ember/service';
import { storageFor } from 'ember-local-storage';
import { isPresent } from '@ember/utils';
import { A } from '@ember/array';
import { task, all as taskAll} from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { ASSET_FORM_TYPES, ASSET_VIEW_CONFIGS, FIELD_LABEL_MAP, MODULE_CONFIG, QUERY_REQUEST_TYPE } from 'freshservice/constants/assets/asset-list-view';
import { action } from '@ember/object';
import { DEFAULT_FILTER_FIELDS, FIELD_TYPE_MAP, FILTER_FIELD_MAP, NUMBER_FIELD_TYPE } from 'freshservice/constants/assets/asset-filter-view';
import { RESTRICTED_FIELDS } from 'freshservice/constants/assets/asset-table-config';
import { ALL_WORKSPACES_OPTION } from 'freshservice/constants/common/form-field-configs/default';
import translatePaths from 'freshservice/utils/translate-path-value';
import { safeJsonParse } from 'freshservice/utils/common';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class AssetsService extends Service {
    @service currentAccount;
    @service currentUser;
    @service store;
    @service intl;
    @service flashMessages;
    @service router;
    @service moment;
    @service('locations') locationsService;
    @service('agents-groups') agentsGroupsService;
    @storageFor('asset') assetLocalStorage;
    @storageFor('sessions/asset') assetSessionStorage;
    @storageFor('module-view/view-preference') tableViewPreference;

    moduleConfig;
    // Localstorage Keys
    localStoreKey;
    assetModuleViewKey;
    assetsListTableHeaderKey;
    assetsListPageParamsKey;
    viewQueryFormPrefKey;
    tableColumnWidthsPrefKey;
    viewQueryHashKey;

    @tracked requestTriggeredFor = QUERY_REQUEST_TYPE.filter;
    @tracked filterInputFormAttributes = new Set();

    registerModuleConfig(moduleConfig = MODULE_CONFIG, reset = false) {
        this.moduleConfig = moduleConfig;
        if ( reset ) {
            const instanceKeys = [
                'localStoreKey', 'assetModuleViewKey', 'assetsListTableHeaderKey', 'assetsListPageParamsKey',
                'viewQueryFormPrefKey', 'tableColumnWidthsPrefKey', 'viewQueryHashKey'
            ];
            instanceKeys.forEach(k => this[k] = null); 
        } else {
            this.localStoreKey = `${this.moduleConfig.module}::${this.currentAccount.id}::${this.currentUser.userId}`;
            this.assetModuleViewKey = `assetModuleViewKey::${this.localStoreKey}`;
            this.assetsListTableHeaderKey = `assetsListTableHeaders::${this.localStoreKey}`;
            this.assetsListPageParamsKey = `assetsListPageParams::${this.localStoreKey}`;
            this.viewQueryFormPrefKey = `assetsListQueryFormVisiblity::${this.localStoreKey}`;
            this.tableColumnWidthsPrefKey = `assetsListTableColumnWidths::${this.localStoreKey}`;
            this.viewQueryHashKey = `assetListQueryHash::${this.localStoreKey}`;
        }
    }

    // getter and setter for module view
    get moduleView() {
        return this.assetLocalStorage.get(this.assetModuleViewKey) || this.moduleConfig.defaultView;
    }

    set moduleView(viewId) {
        isPresent(viewId) && this.isValidView(viewId) && this.assetLocalStorage.set(this.assetModuleViewKey, viewId);
    }

    // getter and setter for filter sidepane visiblity pref
    get viewQueryFormPref() {
        return this.assetLocalStorage.get(this.viewQueryFormPrefKey) || false;
    }

    set viewQueryFormPref(perf) {
        this.assetLocalStorage.set(this.viewQueryFormPrefKey, perf);
    }

    // getter and setter for tableHeaders
    // headers are fetched either from localstorage
    get tableHeaders() {
        const tableHeaders = this.assetLocalStorage.get(this.assetsListTableHeaderKey);
        return typeof tableHeaders === 'string' ? safeJsonParse(tableHeaders) : tableHeaders;
    }

    set tableHeaders(headers) {
        this.assetLocalStorage.set(this.assetsListTableHeaderKey, headers);
    }


    // set queryParams
    /**
     * @description Getter/setter for queryParams 
     */

    get queryParams() {
        return this.assetSessionStorage.get(this.assetsListPageParamsKey);
    }

    set queryParams(params) {
        if(params) {
            params = {...params};
            delete params.query_hash;
        }
        this.assetSessionStorage.set(this.assetsListPageParamsKey, params);
    }

    // from SS // LS    
    /**
     * @description queryHash retrieved from session / local storage
     * Multi tab scenarios,
     * where each tab will contain its independent queryHash, if tab 1 and 2 are opened
     * and if the filter is updated in tab 2, then the tab 1 should retains its query hash
     */
    get queryHash() {
        return (
            this.assetSessionStorage.get(this.viewQueryHashKey) ||
            this.assetLocalStorage.get(this.viewQueryHashKey)
        );
    }

    set queryHash(value) {
        !value && (value = '');
        this.assetSessionStorage.set(this.viewQueryHashKey, value);
        this.assetLocalStorage.set(this.viewQueryHashKey, value);
    }

    /**
     * @description Table column headers preference key, getter/setter
    */

    get tableColumnWidthPref() {
        return this.assetLocalStorage.get(this.tableColumnWidthsPrefKey);
    }

    set tableColumnWidthPref(value) {
        this.assetLocalStorage.set(this.tableColumnWidthsPrefKey, value);
    }


    // getter for view preference, value - card | table
    get viewPreference() {
        return this.tableViewPreference.get(this.localStoreKey);
    }

    getAssetTypeFieldsById(assetTypeId) {
        const assetType = this.store.peekAll('asset-type-field').findBy('assetTypeId', assetTypeId);
        const subAssetTypeIds = new Set(assetType?.subAssetTypeIds);
        return this.store.peekAll('asset-type-field').filter(assetType => subAssetTypeIds.has(assetType.id));
    }

    getAssetTypeList(assetRefId) {
        return this.store.peekAll('asset-type').filter(assetType => +assetType.assetTypeRefId === assetRefId && assetType.visible);
    }
    
    getAssetByAssetRefId(assetRefId) {
        return this.store.peekAll('asset-type').filterBy('assetTypeRefId', assetRefId).findBy('parentAssetTypeId', null);
    }

    /**
     * @todo After backend integration for views, we need to update this to @task and trigger a API call instead 
     * @description Fetch the views and update it to a store via constant
     * @param all | deleted viewId
     * @returns ViewObject | All Views
     */
    getViews(viewId) {
        const peekViewList = () => this.store.peekAll(this.moduleConfig.moduleViewModel);
        let viewList = peekViewList();
        
        if (!viewList.length) {
            // this will be moved to a API call instead after backend APIs are ready for view list
            this.store.pushPayload({
                [this.moduleConfig.moduleViewModel]: ASSET_VIEW_CONFIGS(this.moment).map(view => {
                    view.name = this.intl.t(view.name, { module: this.intl.t(this.moduleConfig.moduleLabel), ...view.t });
                    return view;
                })
            });
            viewList = peekViewList();
        }
        
        return isPresent(viewId) ? viewList.find(view => view.id === viewId) : viewList;
    }

    // actions
    /**
     * @description Triggered when asset list API call fails
     */
    @action
    showFailureToast() {
        this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
    }

    // tasks
    @(task(function* (rootModule, assetRefId, assetTypeId) {
        // When inventory page is introduced, TODO: assetRefId should be passed as null and we need to fetch all the asset sub types
        // Check if the assetTypeId already exist,
        if (+assetTypeId === -1) assetTypeId = null;
        let rootAssetType = this.getAssetByAssetRefId(assetRefId), fetchTypeFields;
        if (!rootAssetType) {
            let assetTypes = yield this.store.query('asset-type', {asset_type_ref_id: assetRefId}).catch(this.showFailureToast)
            assetTypes.forEach(assetType => assetType.assetTypeRefId = assetRefId);
            rootAssetType = this.getAssetByAssetRefId(assetRefId);
        }
        // Find the asset type by assetType ID
        const taskList = [];

        // Fetch location choices
        taskList.push(this.locationsService.fetch());

        assetTypeId = +assetTypeId || +rootAssetType.id;
        if (!this.getAssetTypeFieldsById(assetTypeId)?.length) {
            fetchTypeFields = this.store.query('asset-type-field', {    
                asset_type_id: assetTypeId
            });
            fetchTypeFields.catch(this.showFailureToast);
            taskList.push(fetchTypeFields);
        }

        taskList.push(this.agentsGroupsService.taskInstance);

        // Wait for all the tasks to be completed
        yield taskAll(taskList);
        
        if(fetchTypeFields) {
            fetchTypeFields.lastObject.assetTypeId = assetTypeId;
            fetchTypeFields.lastObject.subAssetTypeIds = fetchTypeFields.map(assetTypeField => assetTypeField.id);
        }
        
        return this.prepareAssetFormFields(rootModule, assetRefId, this.getAssetTypeFieldsById(assetTypeId), true, false, ASSET_FORM_TYPES.FILTER);
    }).restartable()) fetchAssetTypeFields;

    prepareAssetFormFields(rootModule, assetRefId, assetTypeFields, includeFieldChoices, includeFieldsForExport, formType) {
        let fieldList = A([...translatePaths(DEFAULT_FILTER_FIELDS, this.intl)]), fieldName;
        const overrideRequiredField = [ASSET_FORM_TYPES.EXPORT, ASSET_FORM_TYPES.FILTER].includes(formType);
        assetTypeFields.toArray().flatMap(d => d.fields).forEach(field => {
            if (RESTRICTED_FIELDS.has(field.name)) {return}
            // Consumed inside view-query-form component
            NUMBER_FIELD_TYPE.includes(field.field_type) && this.filterInputFormAttributes.add(field.name);

            fieldName = FILTER_FIELD_MAP[field.name] || field.name;
            field = {
                ...field,
                id: field.id || fieldName,
                name: fieldName,
                label: FIELD_LABEL_MAP[fieldName] || field.label,
                field_type: FIELD_TYPE_MAP[fieldName] || FIELD_TYPE_MAP[field.field_type],
                // Remove required for filter and export form types
                required: overrideRequiredField ? false : field.required,
                nested_fields: field.levels
            };
            
            // remove the below cond on ERM cleanup and move tree_view_select_field to constant FIELD_TYPE_MAP 
            if (field.name === 'asset_type')
                field.field_type = 'tree_view_select_field';

            if (field.field_type) {
                // If support field type
                includeFieldChoices && this.updateFieldChoices(rootModule, field, assetRefId);
                fieldList.push(field);
            } else if (includeFieldsForExport) {
                fieldList.push(field);
            }
        });
        return fieldList;
    }

    updateFieldChoices(rootModule, field, assetRefId) {
        switch(field.name) {
            case 'workspace_id':
                this.currentAccount.isMultiWorkspaceMode && (field.choices = [
                    {...translatePaths(ALL_WORKSPACES_OPTION, this.intl), id: GLOBAL_WORKSPACE_DISPLAY_ID},
                    ...this.currentUser.getPrivilegedWorkspaces(this.moduleConfig.workspacePrivilege).map(w => ({...w.toJSON(), id: +w.id}))
                ]);
                break;
            case 'asset_type':
                field.choices = this.store.peekAll('asset-type')
                    .filter(assetType => +assetType.assetTypeRefId === assetRefId && assetType.visible)
                    .map(assetType => ({id: assetType.id, value: assetType.name}));
                field.choices[0] = {
                    ...field.choices[0],
                    value: this.intl.t('fs.common.module_views.default_views.all', {module: this.intl.t(this.moduleConfig.moduleLabel)}),
                    id: '-1'
                }
                break;
            case 'location':
                field.lookup_config = {
                    data_source: 1,
                    link: `/lookup_choices?field_name=${field.name}&module=${rootModule}`
                };
                break;
            case 'department_id':
                field.label_options = {
                    optionLabelPath: this.currentAccount.hasFeature('department_search') ? 'value' : 'name'
                };
                break;
            case 'impact':
                field.choices = field.choices.map((choice, i) => ({...choice, id: choice.value, value: `${i+1}`}));
                break;
        }
        if (field.field_type === 'custom_dropdown') {
            field.choices = field.choices?.map(choice => ({id: choice.value, ...choice})) || [];
        } else if (field.field_type === 'nested_field') {
            field.label_options = {
                optionLabelPath: 'value'
            };
        }
        !field.choices && (field.choices = []);
    }

    /**
     * @description Validate the view in ASSET_VIEW_CONFIGS
     * @param viewName - all | deleted
     * @returns true | false
     */
    isValidView(viewId) {
        return this.getViews(viewId) ? true : false;
    } 
}
