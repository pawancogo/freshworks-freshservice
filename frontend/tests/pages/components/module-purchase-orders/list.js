import { create, isVisible, clickable, collection, property, fillable, attribute } from 'ember-cli-page-object';

export default create({
	isPageTitleVisible: isVisible('[data-test-id=po-page-title]'),
	isFeedbackButtonVisible: isVisible('[data-test-id=po-feedback-button]'),
	clickFeedbackBtn: clickable('[data-test-id=po-feedback-button]'),
	isFeedbackWidgetVisible: isVisible('.feedback-widget-wrap'),
	fillFeedback: fillable('.feedback-msg-box textarea'),
	submitFeedback: clickable('[data-test-id=feedback-submit-btn]'),
	isNewPOBtnVisible: isVisible('[data-test-id=po-new-btn]'),
	isSidebarToggleBtnVisible: isVisible('[data-test-id=po-sidebar-toggle-btn]'),
	clickSidebarToggleBtn: clickable('[data-test-id=po-sidebar-toggle-btn]'),
	isFilterSidebarVisible: isVisible('.page-sidebar'),
	filterSidebar: {
		scope: '.page-sidebar',
		clickApplyFilter: clickable('[data-test-id=btn-filter-apply]'),
		resetFilter: clickable('[data-test-id=btn-filter-reset]'),
		workspaceDropdown: clickable('[data-test-field-name="workspace_id"] .ember-basic-dropdown-trigger'),
		workspaceOptions: collection('[data-test-field-name="workspace_id"] .ember-power-select-option .ws-name')
	},
	isExportBtnVisible: isVisible('[data-test-id=purchase-order-export]'),
	clickExportBtn: clickable('[data-test-id=purchase-order-export]'),
	isTableBottomNavigationVisible: isVisible('[data-test-id=results-pagination]'),
	clickBottomNavigationNextBtn: clickable('[data-test-id=results-pagination] [data-test-id=next-btn]'),
	tableTopNavigation: {
		scope: '.page-nav-wrap',
		isPrevDisabled: property('disabled', '[data-test-id=pageNavPrev]'),
		isNextDisabled: property('disabled', '[data-test-id=pageNavNext]'),
		clickPrev: clickable('[data-test-id=pageNavPrev]'),
		clickNext: clickable('[data-test-id=pageNavNext]')
	},
	isPOTableVisible: isVisible('[data-test-id=purchase-orders-list-table]'),
	headingCells: collection('[data-test-id=purchase-orders-list-table] .lt-head .lt-column'),
	purchaseOrderRows: collection('[data-test-id=purchase-orders-list-table] .lt-row', {
		cells: collection('.lt-cell'),
	}),
	isDeliveryDateIconVisible: isVisible('[data-test-id=po-date-elapsed-icon]'),
	deliveryDateTooltip: attribute('title', '[data-test-id=po-date-elapsed-icon]'),
});
