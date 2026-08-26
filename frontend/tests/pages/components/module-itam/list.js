import {
    create,
    visitable,
    isVisible,
    hasClass,
    value,
    collection,
    fillable,
    clickable,
    count,
    text,
    triggerable,
} from 'ember-cli-page-object';

// Constants for selectors
const SELECTORS = {
    filterToggleButton: '#view-query-form-trigger',
    assetFilter: '[data-test-id="view-query-form-section"]',
    exportButton: '[data-test-id="export-fields-btn"]',
    // input fields
    assetSearch: '[data-test-id="assets-search"]',
    filterCostField: '[data-test-field-name="cost_246"] input',
    costFieldOperatorClearButton: '[data-test-field-name="cost_246_operator"] .ember-power-select-clear-btn',
    viewList: {
        trigger: '#header-page-title-container button.module-view-list-trigger',
        default: {
            allAssets: '#header-page-title-container .menu-list-container li.custom-view[data-test-allview-id="all"] a',
            last30Days: '#header-page-title-container .menu-list-container li.custom-view[data-test-allview-id="last_30_days"] a',
            deleted: '#header-page-title-container .menu-list-container li.custom-view[data-test-allview-id="deleted"] a',
        }
    },
    applyFilterButton: '[data-test-id="view-query-form-submit"]',
    resetFilterButton: '#view-query-form-reset',
    prevPageButton: '[data-test-id="pageNavPrev"]',
    nextPageButton: '[data-test-id="pageNavNext"]',
    clearSearchButton: '[data-test-id="clear-search"]',
    table: {
        body: '[data-test-ember-table-overflow] table tbody',
        rows: '[data-test-ember-table-overflow] table tbody tr',
        columns: '[data-test-ember-table-overflow] table thead tr th',
        highlightMarker: 'highlight-marker',
        selectRow: '[data-test-id="checkbox-cell"] input',
    },
    columnCustomizer: {
        openButton: '[data-test-id="column-customizer-btn"]',
        updateButton: '.column-customizer-footer-buttons [data-test-id="update"]',
        selectedColumns: '[data-test-id="column-customizer-wrapper"] .module-table-header',
        orderedColumns: '[data-test-id="column-customizer-wrapper"] .module-table-selected-header .selected-header-row',
        checkbox: 'input[data-test-id]',
        removeLastColumnButton: '[data-test-id="column-customizer-wrapper"] .module-table-selected-header:last-child .remove-column'
    },
    export: {
        openButton: '[data-test-id="export-fields-btn"]',
        radioButtons: '[data-test-field-name="exportingType"] input',
        submitButton: '[data-test-id="export-form-submit"]'
    },
    emptyState: {
        wrapper: '.empty-states',
        navigateToDefaultViewButton: '[data-test-id="navigate-default-view"]',
        resetFilterButton: '[data-test-id="no-data-reset-filter"]'
    },
    bulkActions: {
        restoreBtn :'[data-test-id="delete-restore-btn"]',
        deleteForeverBtn :'[data-test-id="delete-forever-btn"]',
        commonDeleteBtn :'[data-test-id="delete-common-btn"]',
        deleteBtn :'[data-test-id="delete-button"]',
        emptyTrash :'[data-test-id="delete-empty-trash"]',
        modalSubmit: '[data-test-id="modal-submit"]',
        confirmationModal: '[data-test-id="module-delete-confirm-modal"]',
        takeActionBtn: '[data-test-id="take-action"]'
    },
    takeActionModal: {
        open: '.cloud-take-action-modal',
        close: '[data-test-id="ember-modal-close"]',
        submit: '[data-test-id="place-req"]',
        summaryDetail: '.sr-summary-detail',
        srCreatedInfo: '.cloud-take-action-modal .sr-card-header .sr-created'
    }
};

export default create({
    visitDashboardPage: visitable('/dashboard'),
    visitCloudListPage: visitable('/cloud-assets'),
    entityRow: collection('.checkbox-cell input', { select: clickable(this) }),
    selectAll: clickable('.select-all-btn input'),

    viewList:{
		open: clickable(SELECTORS.viewList.trigger),
        default: {
            clickAllAssets: clickable(SELECTORS.viewList.default.allAssets),
            clickLast30Days: clickable(SELECTORS.viewList.default.last30Days),
            clickDeleted: clickable(SELECTORS.viewList.default.deleted)
        }
    },

    isFilterVisible: isVisible(SELECTORS.assetFilter),
    isSearchVisible: isVisible(SELECTORS.assetSearch),
    isFilterButton: isVisible(SELECTORS.filterToggleButton),
    isResetFilterButtonVisible: isVisible(SELECTORS.resetFilterButton),

    isExportButtonVivible: isVisible(SELECTORS.exportButton),

    emptyState: {
        isEmptyStateVisible: isVisible(SELECTORS.emptyState.wrapper),
        navigateToDefaultView: clickable(SELECTORS.emptyState.navigateToDefaultViewButton),
        resetFilter: clickable(SELECTORS.emptyState.resetFilterButton),
    },

    // fillers
    searchForAsset: fillable(SELECTORS.assetSearch),
    
    // field values
    searchValue: value(SELECTORS.assetSearch),

    // clickables
    clickFilterToggleButton: clickable(SELECTORS.filterToggleButton),
    clickApplyFilter: clickable(SELECTORS.applyFilterButton),
    clickResetFilter: clickable(SELECTORS.resetFilterButton),
    clickNextPage: clickable(SELECTORS.nextPageButton),
    clickClearSearch: clickable(SELECTORS.clearSearchButton),

    // triggers
    triggerAssetSearch: triggerable('keyup', SELECTORS.assetSearch),

    table: {
        columns: collection(SELECTORS.table.columns, {
            sort: clickable()
        }),
        columnsCount: count(SELECTORS.table.columns),
        rows: collection(SELECTORS.table.rows, {
            isHighlightMarkerVisible: hasClass(SELECTORS.table.highlightMarker),
            selectRow: clickable(SELECTORS.table.selectRow)
        }),
        // keyboard shortcuts
        focusTable: triggerable('focus', SELECTORS.table.body),
        prevRow: triggerable('keydown', SELECTORS.table.body, { eventProperties: { keyCode: 38 } }),
        nextRow: triggerable('keydown', SELECTORS.table.body, { eventProperties: { keyCode: 40 } }),
        openDetailPage: triggerable('keydown', SELECTORS.table.body, { eventProperties: { keyCode: 13 } }),
        goToNextPage: triggerable('keydown', SELECTORS.table.body, { eventProperties: { key: 'ArrowRight', altKey: true } }),
        goToPrevPage: triggerable('keydown', SELECTORS.table.body, { eventProperties: { key: 'ArrowLeft', altKey: true } }),
    },

    columnCustomizer: {
        open: clickable(SELECTORS.columnCustomizer.openButton),
        update: clickable(SELECTORS.columnCustomizer.updateButton),
        orderedColumnsCount: count(SELECTORS.columnCustomizer.orderedColumns),
        removeLastColumn: clickable(SELECTORS.columnCustomizer.removeLastColumnButton),
        selectedColumns: collection(SELECTORS.columnCustomizer.selectedColumns, {
            toggleCheckbox: clickable(SELECTORS.columnCustomizer.checkbox)
        })
    },

    export: {
        open: clickable(SELECTORS.export.openButton),
        radioButtons: collection(SELECTORS.export.radioButtons),
        submit: clickable(SELECTORS.export.submitButton)
    },

    fillCostField: fillable(SELECTORS.filterCostField),
    costFieldValue: value(SELECTORS.filterCostField),
    clearCostFieldOperator: clickable(SELECTORS.costFieldOperatorClearButton),
    bulkActions: {
        deleteEntity: clickable(SELECTORS.bulkActions.commonDeleteBtn),
		deleteConfirmModalExist: isVisible(SELECTORS.bulkActions.confirmationModal),
		submitConfirmation: clickable(SELECTORS.bulkActions.modalSubmit),
        deleteForeverBtn: clickable(SELECTORS.bulkActions.deleteForeverBtn),
        emptyTrash: clickable(SELECTORS.bulkActions.emptyTrash),
        restoreBtn: clickable(SELECTORS.bulkActions.restoreBtn),
        takeActionBtnDisabled: hasClass('disabled', SELECTORS.bulkActions.takeActionBtn),
        takeActionBtnHover: triggerable('mouseenter', SELECTORS.bulkActions.takeActionBtn),
        takeActionBtn: clickable(SELECTORS.bulkActions.takeActionBtn)
	},
    takeActionModal: {
        isVisible: isVisible(SELECTORS.takeActionModal.open),
        closeModal: clickable(SELECTORS.takeActionModal.close),
        submit: clickable(SELECTORS.takeActionModal.submit),
        srCreatedInfo: text(SELECTORS.takeActionModal.srCreatedInfo),
        isSummaryDetailVisible: isVisible(SELECTORS.takeActionModal.summaryDetail)
    }
});