import {
	attribute,
	clickable,
	create,
	isVisible,
	isPresent,
	hasClass,
	text,
	collection,
	visitable,
	isHidden,
	count,
	value,
	property
} from "ember-cli-page-object";

import formFields from "freshservice/tests/pages/components/utils/form-fields";

// Selectors
const SELECTORS = {
	PAGE_TITLE: ".page-title .title",

	// top nav
	TOP_NAV_PAGINATION_TEXT: ".page-nav-text",
	TOP_NAV_PAGINATION_BTNS: ".page-nav-btns",
	TOP_NAV_PAGINATION_PREV_BTN: ".btn-prev",
	TOP_NAV_PAGINATION_NEXT_BTN: ".btn-next",
	TOP_NAV_PAGINATION_PREV_BTN_DISABLED: ".btn-prev.disabled",
	TOP_NAV_PAGINATION_NEXT_BTN_DISABLED: ".btn-next.disabled",

	// table
	ALERTS_TABLE: ".alerts-table",
	TABLE_ROW: ".lt-row",
	TABLE_SELECT_ALL:
		"[data-test-id='alerts-list-select-all'] input[type='checkbox']",
	ALERT_ID_COL_HEADER: "th.cell-alert-id-header",
	TABLE_ROW_CHECKBOXES: "td.cell-alert-check-box-item input[type='checkbox']",
	EMPTY_TABLE_STATE: ".lt-no-data",
	TABLE_BULK_ACTION_OPTIONS: ".bulk-action-options",
	TABLE_BULK_ACTION_RESOLVE: "[data-test-id='btn-mark-as-resolved']",
	SEVERITY_COLUMN: ".lt-row td.cell-alert-severity-item",
	ROW: ".alerts-list-table table tbody tr",

	ALERTS_TABLE_HEADER_COLUMNS: ".alerts-table .lt-head .lt-column",

	COLUMN_CUSTOMIZATION: {
		SUBJECT: "[data-test-id='formattedSubject'] input[type='checkbox']",
		SEVERITY: "[data-test-id='severity'] input[type='checkbox']",
		UPDATED_ON: "[data-test-id='updatedAt'] input[type='checkbox']",
		CREATED_ON: "[data-test-id='createdAt'] input[type='checkbox']",
		RELATED_INCIDENT: "[data-test-id='incidentId'] input[type='checkbox']",
		RESOURCE: "[data-test-id='resource'] input[type='checkbox']",
		TAGS: "[data-test-id='tags'] input[type='checkbox']",
		BTN_APPLY: "[data-test-id='column-customizer'] .btn-primary",
	},

	// table cells
	LT_DATE_CELL: "[data-test-id='date-cell']",
	LT_CHECKBOX: "[data-test-id='checkbox-cell'] input[type='checkbox']",
	LT_CHECKBOX_FIRST: "[data-test-id='checkbox-cell'] input[type='checkbox']:first-child",
	LT_LINK_CELL_INCIDENT_ID:"[data-test-id='go-to-ticket-page']",
	LT_LINK_CELL_ALERT_ID:"[data-test-id='go-to-alerts-list-page']",
	ASSET_MORE_LINK: "[data-name='assets'] .btn-link",
	ASSET_LIST: "ul.dd-list",
	ASSET_LIST_ITEM: "ul.dd-list li",
	ACKNOWLEDGED_BY_CELL: 'a.requester-cell-name',
	// pagination
	BOTTOM_PAGINATION: ".ember-pagination",
	BOTTOM_PAGINATION_PAGES: ".pagination__page",
	BOTTOM_PAGINATION_PREV_BTN: ".ember-pagination .pagination__previous",
	BOTTOM_PAGINATION_NEXT_BTN: ".ember-pagination .pagination__next",
	BOTTOM_PAGINATION_PREV_BTN_DISABLED:
		".ember-pagination .pagination__previous.pagination__link--disabled",
	BOTTOM_PAGINATION_NEXT_BTN_DISABLED:
		".ember-pagination .pagination__next.pagination__link--disabled",

	// filter
	FILTER_ICON: ".filter-icon",
	FILTER_ROW: ".page-sidebar .filter-row",
	FILTER_APPLY_BTN: ".btn-filter-apply",
	FILTER_APPLY_BTN_NEW: '[data-test-id="view-query-form-submit"]',
	FILTER_CANCEL_BTN: ".btn-filter-cancel",
	FILTER_FIELD_CREATED_ON:
		"[data-test-field-name='filter-field-created_at'] .ember-power-select-selected-item",
	FILTER_FIELD_UPDATED_ON:
		"[data-test-field-name='filter-field-updated_at'] .ember-power-select-selected-item",
	FILTER_FIELD_SEVERITY:
		"[data-test-field-name='filter-field-severity'] li.ember-power-select-multiple-option",
	FILTER_FIELD_RESOURCE:
		"[data-test-field-name='filter-field-resource'] li.ember-power-select-multiple-option",
	FILTER_NO_RESULTS_FOUND:
		".filter-row .ember-power-select-option--no-matches-message",

	// auto refresh
	AUTO_REFRESH_NOTIFICATION: "[data-test-id='refresh-notification']",

	// add integrations
	ADD_INTEGRATIONS: ".add-integration",
	ENABLE_AMS: ".enable-ams",
	TOGGLE_ARCHIVED_VIEW_LINK: ".alert-list-navigation-link",


	// Alerts VIEW PAGE SELECTORS
	SELECTED_ALERT_VIEW: '.view-selected',
	CALENDER_UPDATE_BTN:'.date-range-dropdown-content .btn-primary',

	CUSTOM_TEXT_ITEM: '.cell_custom_text_item',
	CUSTOM_NUMBER_ITEM: '.cell_custom_number_item',
	CUSTOM_DECIMAL_ITEM: '.cell_custom_decimal_item',
	CUSTOM_DATE_ITEM: '.cell_custom_date_time_item',
	CUSTOM_URL_ITEM_LINK: '.cell_custom_url_item a',
	CUSTOM_PARAGRAPH_ITEM: '.cell_custom_paragraph_item'

};

export default create({
	// visit
	visit: visitable("/alerts"),

	//attributes
	linkCellTicketURL: attribute('href',SELECTORS.LT_LINK_CELL_INCIDENT_ID),
	linkCellIdURL: attribute('href',SELECTORS.LT_LINK_CELL_ALERT_ID),
	isFilterBtnDisabled: attribute("disabled",SELECTORS.FILTER_APPLY_BTN),
	// texts
	title: text(SELECTORS.PAGE_TITLE),
	topNavText: text(SELECTORS.TOP_NAV_PAGINATION_TEXT),
	filterFieldCreatedOn: text(SELECTORS.FILTER_FIELD_CREATED_ON),
	filterFieldUpdatedOn: text(SELECTORS.FILTER_FIELD_UPDATED_ON),
	noResultsFoundText: text(SELECTORS.FILTER_NO_RESULTS_FOUND),
	autoRefreshNotificationText: text(SELECTORS.AUTO_REFRESH_NOTIFICATION),
	dateCellText: text(SELECTORS.LT_DATE_CELL),
	emptyStateText: text(SELECTORS.EMPTY_TABLE_STATE),
	linkCellTicketText: text(SELECTORS.LT_LINK_CELL_INCIDENT_ID),
	linkCellIdText: text(SELECTORS.LT_LINK_CELL_ALERT_ID),
	acknowledgedByText: text(SELECTORS.ACKNOWLEDGED_BY_CELL),

	// presence
	hasTable: isPresent(SELECTORS.ALERTS_TABLE),
	hasFilterIcon: isPresent(SELECTORS.FILTER_ICON),
	hasTopNavText: isPresent(SELECTORS.TOP_NAV_PAGINATION_TEXT),
	hasTopNavBtns: isPresent(SELECTORS.TOP_NAV_PAGINATION_BTNS),
	hasPagination: isPresent(SELECTORS.BOTTOM_PAGINATION),
	hasFilterFieldCreatedOn: isPresent(SELECTORS.FILTER_FIELD_CREATED_ON),
	hasFilterFieldUpdatedOn: isPresent(SELECTORS.FILTER_FIELD_UPDATED_ON),
	hasFilterFieldSeverity: isPresent(SELECTORS.FILTER_FIELD_SEVERITY),
	hasFilterFieldResource: isPresent(SELECTORS.FILTER_FIELD_RESOURCE),
	hasAddIntegrationsCard: isPresent(SELECTORS.ADD_INTEGRATIONS),
	hasEnableAmsCard: isPresent(SELECTORS.ENABLE_AMS),

	// visible
	isTableEmpty: isVisible(SELECTORS.EMPTY_TABLE_STATE),
	isFilterApplyBtnVisible: isVisible(SELECTORS.FILTER_APPLY_BTN),
	isFilterCancelBtnVisible: isVisible(SELECTORS.FILTER_CANCEL_BTN),
	isBulkActionOptionsVisible: isVisible(SELECTORS.TABLE_BULK_ACTION_OPTIONS),
	isAssetsVisible: isVisible(SELECTORS.ASSET_MORE_LINK),
	isAssetsDropdownVisible: isVisible(SELECTORS.ASSET_LIST),

	// hidden
	hasNoPagination: isHidden(SELECTORS.BOTTOM_PAGINATION),
	hasNoDisabledPrevBtn: isHidden(SELECTORS.BOTTOM_PAGINATION_PREV_BTN_DISABLED),
	hasNoDisabledNextBtn: isHidden(SELECTORS.BOTTOM_PAGINATION_NEXT_BTN_DISABLED),
	hasNoDisabledPrevBtnTopNav: isHidden(
		SELECTORS.TOP_NAV_PAGINATION_PREV_BTN_DISABLED
	),
	hasNoDisabledNextBtnTopNav: isHidden(
		SELECTORS.TOP_NAV_PAGINATION_NEXT_BTN_DISABLED
	),
	hasNoSelectAllCheckbox: isHidden(SELECTORS.TABLE_SELECT_ALL),
	isAssetsHidden: isHidden(SELECTORS.ASSET_MORE_LINK),

	// count
	numRows: count(SELECTORS.TABLE_ROW),
	numPages: count(SELECTORS.BOTTOM_PAGINATION_PAGES),

	// hasClass
	isTopNavPrevBtnDisabled: hasClass(
		"disabled",
		SELECTORS.TOP_NAV_PAGINATION_PREV_BTN
	),
	isTopNavNextBtnDisabled: hasClass(
		"disabled",
		SELECTORS.TOP_NAV_PAGINATION_NEXT_BTN
	),
	isPaginationPrevBtnDisabled: hasClass(
		"pagination__link--disabled",
		SELECTORS.BOTTOM_PAGINATION_PREV_BTN
	),
	isPaginationNextBtnDisabled: hasClass(
		"pagination__link--disabled",
		SELECTORS.BOTTOM_PAGINATION_NEXT_BTN
	),
	isCheckboxDisabled: hasClass("disabled", SELECTORS.LT_CHECKBOX),
	isRowSelected: hasClass("is-selected", SELECTORS.TABLE_ROW),
	isAlertsTableDisabled: hasClass("empty", SELECTORS.ALERTS_TABLE),

	// collection
	allCheckboxes: collection(SELECTORS.TABLE_ROW_CHECKBOXES),
	allFilterRows: collection(SELECTORS.FILTER_ROW),
	filterFieldSeverity: collection(SELECTORS.FILTER_FIELD_SEVERITY),
	filterFieldResource: collection(SELECTORS.FILTER_FIELD_RESOURCE),
	tableHeaderCols: collection(SELECTORS.ALERTS_TABLE_HEADER_COLUMNS),
	severityColumnRows: collection(SELECTORS.SEVERITY_COLUMN),
	rows: collection(SELECTORS.ROW, {
		assets: collection(SELECTORS.ASSET_LIST_ITEM),
		acknowledgedBy: text(SELECTORS.ACKNOWLEDGED_BY_CELL),
		name: text(SELECTORS.CUSTOM_TEXT_ITEM),
		cpuPercentage: text(SELECTORS.CUSTOM_NUMBER_ITEM),
		threshold: text(SELECTORS.CUSTOM_DECIMAL_ITEM),
		alertDate: text(SELECTORS.CUSTOM_DATE_ITEM),
		supportLinkHref: attribute('href', SELECTORS.CUSTOM_URL_ITEM_LINK),
		customChangelog: text(SELECTORS.CUSTOM_PARAGRAPH_ITEM),
	}),

	// clickables
	clickNextPage: clickable(SELECTORS.BOTTOM_PAGINATION_NEXT_BTN),
	navigateToNext: clickable(SELECTORS.TOP_NAV_PAGINATION_NEXT_BTN),
	navigateToPrev: clickable(SELECTORS.TOP_NAV_PAGINATION_PREV_BTN),
	sortByAlertId: clickable(SELECTORS.ALERT_ID_COL_HEADER),
	clickSelectAll: clickable(SELECTORS.TABLE_SELECT_ALL),
	clickFilterIcon: clickable(SELECTORS.FILTER_ICON),
	clickFilterCancel: clickable(SELECTORS.FILTER_CANCEL_BTN),
	clickFilterApply: clickable(SELECTORS.FILTER_APPLY_BTN),
	clickAutoRefreshNotification: clickable(SELECTORS.AUTO_REFRESH_NOTIFICATION),
	clickCheckbox: clickable(SELECTORS.LT_CHECKBOX),
	clickFirstCheckBox: clickable(SELECTORS.LT_CHECKBOX, { at: 0 }),
	clickMarkAsResolved: clickable(SELECTORS.TABLE_BULK_ACTION_RESOLVE),
	clickRelatedIncColCustCheckbox: clickable(SELECTORS.COLUMN_CUSTOMIZATION.RELATED_INCIDENT),
	clickColCustApply: clickable(SELECTORS.COLUMN_CUSTOMIZATION.BTN_APPLY),
	clickMoreAssets: clickable(SELECTORS.ASSET_MORE_LINK),

	// value
	checkBoxValue: value(SELECTORS.LT_CHECKBOX),

	// property
	isSelectAllChecked: property("checked", SELECTORS.TABLE_SELECT_ALL),
	isSelectAllCheckboxIndeterminate: property("indeterminate", SELECTORS.TABLE_SELECT_ALL),
	allCheckboxesChecked: property("checked", SELECTORS.TABLE_ROW_CHECKBOXES, { multiple: true }),
	isSubjectColCustChecked: property("checked", SELECTORS.COLUMN_CUSTOMIZATION.SUBJECT),
	isSeverityColCustChecked: property("checked", SELECTORS.COLUMN_CUSTOMIZATION.SEVERITY),
	isUpdatedOnColCustChecked: property("checked", SELECTORS.COLUMN_CUSTOMIZATION.UPDATED_ON),
	isCreatedOnColCustChecked: property("checked", SELECTORS.COLUMN_CUSTOMIZATION.CREATED_ON),
	isRelatedIncColCustChecked: property("checked", SELECTORS.COLUMN_CUSTOMIZATION.RELATED_INCIDENT),
	isTagsColCustChecked: property("checked", SELECTORS.COLUMN_CUSTOMIZATION.TAGS),


	archivedListLink:{
		scope:SELECTORS.TOGGLE_ARCHIVED_VIEW_LINK,
		linkSrc: attribute('href')
	},

	// form fields
	formUtils: formFields,

	// below cases are for testing alerts view
	selectedViewText: text(SELECTORS.SELECTED_ALERT_VIEW),
	dateRange: {
		select: clickable(SELECTORS.CALENDER_UPDATE_BTN)
	},
	applyFilterBtn:{
		scope: SELECTORS.FILTER_APPLY_BTN_NEW,
		isDisabled: property('disabled'),
		click: clickable()
	}
});
