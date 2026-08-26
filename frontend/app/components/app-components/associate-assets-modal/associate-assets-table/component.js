import { action, computed } from '@ember/object';
import Component from '@glimmer/component';
import { A, isArray } from '@ember/array';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { ASSET_TABLE_CONFIG, ASSET_TYPE_FIELD_PER_PAGE, MIN_SEACH_LEN, SERVICE_DEFAULT_FIELDS } from 'freshservice/constants/app-components/associate-assets';
import { TABLE_CONFIG } from 'freshservice/constants/module-table';
import { tableHeadersBuilder } from 'freshservice/utils/ember-table-utils';
import { COLUMN_CUSTOMIZER_EVENTS } from 'freshservice/constants/module-view';
import unEscapeSpecialChars from 'freshservice/utils/unescape-special-chars';

export default class AppComponentsAssociateAssetsTableComponent extends Component {
    @service fetch;
    @service intl;
    @service store;
    @service flashMessages;
    @service currentAccount;
    @service columnCustomizer;
    @service('services') servicesService;

    @tracked assetTypeFieldList = A([]);
    @tracked assetTypeFieldFilteredList = A([]);
    @tracked defaultFieldCount = 0;
    @tracked searchTerm = '';
    @tracked showAssetTypeFieldDropdown = false;
    @tracked isColumnCustomizerVisible;
    @tracked fetchingAssetTypeFields = true;
    @tracked selectedHeaderCount = 0;
    @tracked serviceTypeModel = null;
    @tracked columnCustomizerTypeFieldList = null;
    @tracked serviceDefaultFields = null;
    @tracked columnCustomizerHeaders = A([]);

    assetTypeFieldAutoComplDropdown;
    defaultFieldMap = {};
    minSearchLen = MIN_SEACH_LEN;
    moduleConfig = ASSET_TABLE_CONFIG;

    @computed('args.fetchAssetData.lastPerformed.isFinished')
    get isDataLoading() {
        return !this.args.fetchAssetData?.lastPerformed?.isFinished;
    }

    get headers() {
        return this.store.peekAll('asset-association-table-header');
    }

    get meta() {
        return this.args.assetTableMeta;
    }

    get isServiceType() {
        return this.args.assetSubType === 'service';
    }

    get defaultFieldText() {
        return this.intl.t('fs.common.column_customizer.default_field');
    }

    get columns() {
        let tableConfig = {
            ...TABLE_CONFIG,
						UNESCAPE_HEADER_LABEL: true,
            PRESERVE_VALUE_PATH: true,
            CELL_COMPONENTS_MAP: {
                workspace_id: 'module-itil-common/ember-table-components/workspace-cell'
            }
        };
        tableConfig['DEFAULT_CHECKBOX_COLUMN']['checkboxHint'] = 'name'; //hint to associate the checkbox to a column in the table(a11y screen reader purposes)
        if(this.isServiceType && this.meta) {
            const health = this.meta.labels.find((data) => data.key === `health_${this.serviceTypeModel.value.id}`)?.name;
            tableConfig.CELL_COMPONENTS_MAP[health] = 'module-ams/services/health-status';
        }
        if ( !this.args.isMultiSelect ) {
            tableConfig.DEFAULT_CHECKBOX_COLUMN = {
                ...tableConfig.DEFAULT_CHECKBOX_COLUMN,
                cellComponent: 'ui-components/ember-table-wrapper/common-cell-components/radio-cell',
                radioInputName: 'asset-radio',
                onRadioSelect: this.onRadioSelect
            }
        }
        return tableHeadersBuilder({
            headers: this.headers,
            tableConfig: tableConfig,
            checkboxColumn: tableConfig.DEFAULT_CHECKBOX_COLUMN,
            fixedColsDragHandleColumn: tableConfig.FIXED_COLS_DRAG_HANDLE_COLUMN
        });
    }

    get rows() {
        const assetList = this.args.assetList;
        // check if workspace_id is in selected column
        if ( isArray(assetList) && assetList.length > 0 && assetList[0].workspace_id ) {
            return assetList.map(asset => {
                if ( asset.workspace_id ) {
                    asset.workspace = this.store.peekRecord('workspace', asset.workspace_id);
                }
                return asset;
            });
        }
        return assetList;
    }

    get selectedHeaders() {
        return this.columnCustomizerHeaders.filter(header => header.selected);
    }

    get assetTypeFieldSelected() {
        let assetTypeFieldSelected = {};
        this.selectedHeaders.forEach(header => assetTypeFieldSelected[header.name] = true);
        return assetTypeFieldSelected;
    }

    get searchDisabled() {
        return this.fetchingAssetTypeFields || this.selectedHeaderCount >= this.moduleConfig.maxColSelection;
    }

    get columnCustomizerServiceFields() {
        const assetList = this.assetTypeFieldList;
        let tempAssetTypeFieldList = this.fetchFilteredAssetTypeFields(assetList, this.args.selectedAssetType.label);
        const tempDefaultAssetFields = this.fetchFilteredAssetTypeFields(assetList, this.defaultFieldText);
        let defaultAssetFields = [];
        this.serviceDefaultFields.forEach((field) => {
            defaultAssetFields.push(tempDefaultAssetFields.find((tempField)=> tempField.name === field || tempField.required));
        })

        return tempAssetTypeFieldList.concat(defaultAssetFields);
    }

    constructor() {
        super(...arguments);
        this.fetchAssetTypeFieldsList();
        this.registerColumnCustomizerEvents();
        if(this.isServiceType) {
            this.serviceTypeModel = this.servicesService.getServiceAsset.perform();
            this.serviceDefaultFields = SERVICE_DEFAULT_FIELDS;
            if(this.currentAccount.isMultiWorkspaceMode && !this.serviceDefaultFields.includes('workspace_id')) {
                this.serviceDefaultFields.push('workspace_id');
            }
        }
    }

    registerColumnCustomizerEvents() {
        this.columnCustomizer.on(COLUMN_CUSTOMIZER_EVENTS.DATA_INIT, this.setColumnCustomizerHeaders);
        this.columnCustomizer.on(COLUMN_CUSTOMIZER_EVENTS.COL_REMOVED, this.removeSelectedHeader);
        this.columnCustomizer.on(COLUMN_CUSTOMIZER_EVENTS.DESTROY, this.onColumnCustomizerClose);
    }

    refreshData(page, refreshMeta, moveFocusToTable) {
        this.args.fetchAssetData.perform(page, refreshMeta, moveFocusToTable);
    }

    fetchAssetTypeFieldsList() {
        if ( this.store.peekAll('asset-type-field').length > 0 ) {
            this.fetchingAssetTypeFields = false;
            this.assetTypeFieldList = this.store.peekRecord('asset-type-field', 1).fields;
            return;
        }
        Promise.all([
            this.fetchAssetTypeFields(1, 'default_fields'),
            this.fetchAssetTypeFields(1, 'type_fields')
        ]).then(() => {
            this.store.pushPayload({ 'asset-type-field' : { id: 1, fields: this.assetTypeFieldList } });
            this.fetchingAssetTypeFields = false;
        });
    }

    fetchFilteredAssetTypeFields(assetList, filterTypeField) {
        return assetList.filter(typeField =>{
            return typeField?.ancestry?.find(ancestry => ancestry.indexOf(filterTypeField) > -1);
        })
    }

    updateColumns(columns) {
        const payload = {
            fields: Object.keys(columns).map(colName => {
                const field = {
                    position: columns[colName]
                };
                isNaN(+colName) ? (field.name = colName) : (field.type_field_id = +colName);
                return field;
            }),
            module: this.args.moduleName
        };
        if(this.args.assetSubType) {
            payload.asset_type = this.args.assetSubType;
        }
        this.store.peekRecord('asset-association-table-header', 'name').updateColumnConfigurations(payload).then(() => {
            this.isColumnCustomizerVisible = false;
            this.flashMessages.success(this.intl.t('fs.common.column_customizer.updated'));
            this.refreshData(1, true);
        }).catch(() => {
            this.flashMessages.danger(this.intl.t('fs.common.column_customizer.error_update'));
        });
    }

    fetchAssetTypeFields(page, fieldType) {
        let url = `asset-type-fields?field_type=${fieldType}&per_page=${ASSET_TYPE_FIELD_PER_PAGE}&page=${page}`;
        return new Promise( resolve => {
            this.fetch.request(url).then(data => {
                if ( data.default_fields ) {
                    data.default_fields.forEach(field => {
                        this.defaultFieldMap[field.name] = true;
                        field.ancestry = [this.defaultFieldText];
                    });
                }
								if (data[fieldType] && Array.isArray(data[fieldType])) {
									data[fieldType] = data[fieldType].map((field) => {
										if (field.label) {
											return {
												...field,
												label: unEscapeSpecialChars(field.label)
											};
										}
										return field;
									});
								}
                this.assetTypeFieldList = this.assetTypeFieldList.concat(data.default_fields || data.type_fields);
                if ( fieldType === 'default_fields' ) {
                    this.defaultFieldCount = data.default_fields.length;
                    resolve(true);
                } else if ( fieldType === 'type_fields' && page === 1 && data.meta && data.meta.type_fields_count - (this.assetTypeFieldList.length - this.defaultFieldCount) > 0 ) {
                    var remainingRecordCount = data.meta.type_fields_count - (this.assetTypeFieldList.length - this.defaultFieldCount);
                    var remainingPages = parseInt((remainingRecordCount / ASSET_TYPE_FIELD_PER_PAGE) + (remainingRecordCount % ASSET_TYPE_FIELD_PER_PAGE > 0));
                    var promises = [...Array(remainingPages).keys()].map(() => {
                        page++;
                        return this.fetchAssetTypeFields(page, fieldType);
                    });
                    Promise.all(promises).finally(resolve.bind(this, true));
                } else {
                    resolve(true);
                }
            }).catch(resolve.bind(this, true));
        });
    }

    // actions

    // Table actions
    @action
    setPageNav({ page }) {
        this.refreshData(page, false, true);
    }

    @action
    onRadioSelect(row) {
        this.args.onRowSelection(A([row]));
    }

    @action
    columnCustomizerCallback({ columns }) {
        this.onSearchInputClear();
        columns && this.updateColumns(columns);
    }

    @action
    onAssetTypeFieldSearch() {
        this.showAssetTypeFieldDropdown = false;
        let searchVal = this.searchTerm.trimLeft().toLocaleLowerCase();
        if ( searchVal.length < MIN_SEACH_LEN ) {
            this.assetTypeFieldFilteredList = A([]);
            this.showAssetTypeFieldDropdown = false;
            return;
        }
        const assetTypeFieldSelected = this.assetTypeFieldSelected;
        this.assetTypeFieldFilteredList = this.columnCustomizerTypeFieldList.filter(typeField =>
            !assetTypeFieldSelected[typeField.type_field_id || typeField.name] && (
                typeField.label.toLocaleLowerCase().indexOf(searchVal) > -1 ||
                typeField?.ancestry?.find(ancestry => ancestry.toLocaleLowerCase().indexOf(searchVal) > -1)
            )
        );
        this.showAssetTypeFieldDropdown = true;
        (this.assetTypeFieldFilteredList.length || this.searchTerm.length > this.minSearchLen) && this.assetTypeFieldAutoComplDropdown.actions.open();
    }

    @action
    onSearchInputClear() {
        this.searchTerm = '';
        this.showAssetTypeFieldDropdown = false;
        this.assetTypeFieldFilteredList = A([]);
        this.assetTypeFieldAutoComplDropdown.actions.close();
    }

    @action
    addAssetTypeField(col) {
        const existingHeader = this.columnCustomizerHeaders.find(header => header.name === col.name);
        if ( existingHeader ) {
            existingHeader.selected = true;
        } else {
            col = this.store.createFragment('fragments/generic/table-header', {
                ...col,
                name: col.type_field_id || col.name,
                key: col.type_field_id || col.name,
                selected: true,
                nested_headers: A([])
            });
            this.columnCustomizerHeaders.push(col);
        }
        this.selectedHeaderCount++;
        this.onSearchInputClear();
        this.columnCustomizer.refreshColumnCustomizerData(this.columnCustomizerHeaders);
    }

    @action
    initializeAutocompleteDropdown(dropdown) {
        this.assetTypeFieldAutoComplDropdown = dropdown;
    }

    @action
    setColumnCustomizerHeaders() {
        let headers = A([]);
        this.store.peekAll('asset-association-table-header').toArray().forEach( header => {
            if ( header.isNestedField ) {
                return;
            }
            headers.push(
                this.store.createFragment('fragments/generic/table-header', { ...header.toJSON(), label: unEscapeSpecialChars(header.label) })
            )
        });
        this.columnCustomizerHeaders = headers;
        this.selectedHeaderCount = this.columnCustomizerHeaders.length;
    }

    @action
    onColumnCustomizerOpen() {
        this.isColumnCustomizerVisible = true;
        this.columnCustomizerTypeFieldList = this.isServiceType ? this.columnCustomizerServiceFields : this.assetTypeFieldList;
    }

    @action
    onColumnCustomizerClose() {
        this.isColumnCustomizerVisible = false;
        this.setColumnCustomizerHeaders();
    }

    @action
    removeSelectedHeader(refreshedList) {
        this.columnCustomizerHeaders = refreshedList;
        this.selectedHeaderCount = this.columnCustomizerHeaders.length;
    }

    @action
    onTableDestroy() {
        this.store.unloadAll('asset-association-table-header');
        this.isColumnCustomizerVisible = false;
    }

	willDestroy() {
        super.willDestroy(...arguments);
        this.store.unloadAll('asset-association-table-header');
        this.columnCustomizer.off(COLUMN_CUSTOMIZER_EVENTS.DATA_INIT, this.setColumnCustomizerHeaders);
        this.columnCustomizer.off(COLUMN_CUSTOMIZER_EVENTS.COL_REMOVED, this.removeSelectedHeader);
        this.columnCustomizer.off(COLUMN_CUSTOMIZER_EVENTS.DESTROY, this.onColumnCustomizerClose);
	}
}
