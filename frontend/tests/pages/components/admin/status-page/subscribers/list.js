import {
    clickable,
    collection,
    count,
    create,
    hasClass,
    isVisible,
    text,
    isPresent
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	PAGE_TITLE: ".subscriber-header .title-normal",
    ALL_SUBSCRIBERS_TAB: ".tabs__items [aria-controls='all']",
    ALL_SUBSCRIBERS_TABLE: "#all-subscribers-table",
    MORE_ACTIONS_BTN: '[data-test-id="drop-down-btn-more-dots"]',
    ALL_SUBSCRIBERS_TABLE_ROWS: "#all-subscribers-table table tbody tr",
    ACTIVE_SUBSCRIBERS_TABLE_ROWS: "#active-subscribers-table table tbody tr",
    UNVERIFIED_SUBSCRIBERS_TABLE_ROWS: "#unverified-subscribers-table table tbody tr",
    NEXT_BTN: "[data-test-id='next-btn']",
    ACTIVE_SUBSCRIBERS_TAB: "[aria-controls='active']",
    UNVERIFIED_SUBSCRIBERS_TAB: "[aria-controls='unverified']",
    SORT_EMAIL_COLUMN_HEADER: '.cell_default_email_header',
    ALL_SUBSCRIBERS_EMPTY_TEXT: '#all .empty-message',
    CLICK_DROPDOWN_BTN: '.ember-basic-dropdown-trigger',
    IMPORT_SUBSCRIBER_BUTTON: '[data-test-id="subscriber-import-button"]',
    IMPORT_MODEL_PRESENT: '[data-test-field-name="subscribersAttachement"]',
    MAX_LIMIT_BANNER: '[data-test-id="max-limit-banner"]',
    IMPORT_MODAL: '.subscribers-import-side-modal'
}

export default create({
	pageTitle: text(SELECTORS.PAGE_TITLE),
    allSubscribersTabActive: hasClass('active', SELECTORS.ALL_SUBSCRIBERS_TAB),
    allSubscribersTableVisible: isVisible(SELECTORS.ALL_SUBSCRIBERS_TABLE),
    allSubscribersTableRowCount: count(SELECTORS.ALL_SUBSCRIBERS_TABLE_ROWS),
    activeSubscribersTableRowCount: count(SELECTORS.ACTIVE_SUBSCRIBERS_TABLE_ROWS),
    unverifiedSubscribersTableRowCount: count(SELECTORS.UNVERIFIED_SUBSCRIBERS_TABLE_ROWS),
    clickNextPage: clickable(SELECTORS.NEXT_BTN),
    clickActiveSubscribersTab: clickable(SELECTORS.ACTIVE_SUBSCRIBERS_TAB),
    clickUnverifiedSubscribersTab: clickable(SELECTORS.UNVERIFIED_SUBSCRIBERS_TAB),
    clickAllSubscribersTab: clickable(SELECTORS.ALL_SUBSCRIBERS_TAB),
    clickSortEmailHeader: clickable(SELECTORS.SORT_EMAIL_COLUMN_HEADER),
    tableFirstRowColumnValue: collection(SELECTORS.ALL_SUBSCRIBERS_TABLE_ROWS, {
        emailField: text('.cell_default_email_item')
    }),
    emptyText: text(SELECTORS.ALL_SUBSCRIBERS_EMPTY_TEXT),
    isMoreActionsBtnPresent: isPresent(SELECTORS.MORE_ACTIONS_BTN),
    openSubMenu: clickable(SELECTORS.CLICK_DROPDOWN_BTN),
    clickImportSubscriberButton: clickable(SELECTORS.IMPORT_SUBSCRIBER_BUTTON),
    isImportModlePresent: isPresent(SELECTORS.IMPORT_MODEL_PRESENT),
    isBannerPresent: isPresent(SELECTORS.MAX_LIMIT_BANNER),
    isImportModalOpened: isPresent(SELECTORS.IMPORT_MODAL)
});