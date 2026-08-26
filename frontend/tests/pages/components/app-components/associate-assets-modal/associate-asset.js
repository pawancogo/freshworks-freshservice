import {
    create,
    clickable,
    isVisible,
    count,
    collection,
    fillable,
    triggerable
} from 'ember-cli-page-object';

const selectors = {
    associateAssetModal: '.associate-asset-modal',
    columnCustomizerWrapper: '[data-test-id=column-customizer-wrapper]',
    assetTable: '[data-test-ember-table-overflow]',
    isAssetListEmpty: '.empty-states',

    columnCustomizerSearchBox: '[data-test-id=column-customizer-wrapper] .ember-basic-dropdown',
    
    assetTypeFieldList: '[data-test-id=asset-display-field-list]',
    assetTypeFieldRow: '.asset-type-field-row',
    assetTypeFieldNoResults: '[data-test-id=atf-no-results]',
    
    tableBodyRow: '[data-test-ember-table] tbody tr.et-tr',
    tableSelectAllCheckbox: '[data-test-ember-table] thead tr.et-tr input[type=checkbox]',
    tableSelectedHeaderList: '.module-table-selected-header',

    // buttons
    toggleAssociateAssetBtn: '[data-test-id=associate-asset-btn]',
    closeModalBtn: '[data-test-id=ember-modal-close]',
    associateAssetBtn: '[data-test-id=modal-submit]',
    configureColumnsBtn: '[data-test-id=column-customizer-btn]',
    removeColConfigBtn: '.module-table-selected-header .remove-column',
    updateColConfigBtn: '[data-test-id=update]',
    radioButton: '[data-test-id=asset-radio]',
    checkbox: '[data-test-id=asset-checkbox]',
    pageLink: '[data-test-id=pagination-link]:last-child',

    assetListItem: '[data-test-id=asset-list-item]',

    selectAllCheckbox: '#associate-asset-selectall-checkbox',

    assetListSearch: '[data-test-id=asset-search-bar]',
    searchAssetTypeField: '[data-test-id=search-asset-type-field]'
}

export default create({

    // visibility
    isAssociateAssetModalVisible: isVisible(selectors.associateAssetModal),
    isConfigureColumnsVisible: isVisible(selectors.columnCustomizerWrapper),
    isAssetListEmptyVisible: isVisible(selectors.isAssetListEmpty),
    assetTypeFieldNoResults: isVisible(selectors.assetTypeFieldNoResults),

    // clickables
    clickShowAssociateAssetBtn: clickable(selectors.toggleAssociateAssetBtn),
    clickAssociateAssetCloseBtn: clickable(selectors.closeModalBtn),
    clickAssociateAssetBtn: clickable(selectors.associateAssetBtn),
    clickConfigureColumnsBtn: clickable(selectors.configureColumnsBtn),
    removeColConfigBtn: clickable(selectors.removeColConfigBtn),
    updateColConfigBtn: clickable(selectors.updateColConfigBtn),

    // inputs
    assetListSearchInput: fillable(selectors.assetListSearch),
    searchAssetTypeField: fillable(selectors.searchAssetTypeField),

    focusSearchAssetTypeField: triggerable('focus', selectors.searchAssetTypeField),
    triggerSearchAssetTypeField: triggerable('keyup', selectors.searchAssetTypeField),

    // count
    assetListItemsCount: count(selectors.tableBodyRow),
    selectedColumnsCount: count(selectors.tableSelectedHeaderList),

    // clickables
    selectAllAssetList: clickable(selectors.tableSelectAllCheckbox),
    clickSelectAllAssets: clickable(selectors.selectAllCheckbox),

    // collections
    assetTypeFieldList: collection(selectors.assetTypeFieldList, {
        select: clickable(selectors.assetTypeFieldRow)
    }),

    assetListItems: collection(selectors.assetListItem, {
        isRadioButtonVisible: isVisible(selectors.radioButton),
        clickCheckbox: clickable(selectors.checkbox),
        clickRadioButton: clickable(selectors.radioButton)
    }),

    clickPageLink: clickable(selectors.pageLink),

    assetTable: selectors.assetTable,
    tableBodyRow: selectors.tableBodyRow,
    columnCustomizerSearchBox: selectors.columnCustomizerSearchBox
});
