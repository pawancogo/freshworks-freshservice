import { create, isVisible, clickable, text, attribute /*, hasClass */ } from 'ember-cli-page-object';

const SELECTORS = {
	WIDGET_HEADER: '[data-test-id="status-page-widget-header"]',
	WIDGET_TITLE: '[data-test-id="status-page-widget-title"]',

	// Disruption card selectors (new StatusPageWidget uses Disruption::Widget)
	ASSOCIATED_SM_CARD: '[data-test-id^="disruption-card-"]',
	ASSOCIATED_SM_DISPLAY_ID: '[data-test-id^="disruption-card-"] .display-id',
	ASSOCIATED_SM_STATUS: '[data-test-id="disruption-status"]',
	ASSOCIATED_SM_NAME: '[data-test-id^="disruption-card-"] .disruption-name',
	ASSOCIATED_SM_PUBLISH_INFO: '[data-test-id^="disruption-card-"] .disruption-date-info',
	POST_UPDATE_BTN: '[data-test-id="post-update-btn"]',

	PUBLISH_MSG: '.empty-state-message',
	PUBLISH_MW_BTN: '.publish-btn',
	DISABLED_PUBLISH_MW_BTN: '.publish-btn.disabled',

	// Status page list item (for selecting a page when publishing)
	STATUS_PAGE_LIST_ITEM: '[data-test-id^="status-page-list-item-"]',

	// Disruption card inside the list modal (for post-update flow)
	DISRUPTION_LIST_MODAL_CARD: '.disruption-list-modal [data-test-id^="disruption-card-"]',
}

export default create({
	SELECTORS: SELECTORS,

	widgetExists: isVisible(SELECTORS.WIDGET_HEADER),
	widgetTitleExists: isVisible(SELECTORS.WIDGET_TITLE),

	associatedSMCardExists: isVisible(SELECTORS.ASSOCIATED_SM_CARD),
	associatedSMDisplayId: isVisible(SELECTORS.ASSOCIATED_SM_DISPLAY_ID),
	associatedSMStatus: isVisible(SELECTORS.ASSOCIATED_SM_STATUS),
	associatedSMName: isVisible(SELECTORS.ASSOCIATED_SM_NAME),
	associatedSMPublishInfo: isVisible(SELECTORS.ASSOCIATED_SM_PUBLISH_INFO),
	postUpdateBtnExists: isVisible(SELECTORS.POST_UPDATE_BTN),

	publishMsgExists: isVisible(SELECTORS.PUBLISH_MSG),
	publishMWBtnExists: isVisible(SELECTORS.PUBLISH_MW_BTN),
	disabledPublishMWBtnExists: isVisible(SELECTORS.DISABLED_PUBLISH_MW_BTN),

	// New component uses aria-disabled instead of the HTML disabled attribute
	publishMWBtnDisabled: attribute('aria-disabled', SELECTORS.PUBLISH_MW_BTN),
	associatedSMNameDisabled: attribute('aria-disabled', SELECTORS.ASSOCIATED_SM_CARD),
	postUpdateBtnDisabled: attribute('aria-disabled', SELECTORS.POST_UPDATE_BTN),

	clickPublishMW: clickable(SELECTORS.PUBLISH_MW_BTN),
	clickSMName: clickable(SELECTORS.ASSOCIATED_SM_CARD),
	clickPostUpdateBtn: clickable(SELECTORS.POST_UPDATE_BTN),
	// Selects the first available status page when the publish → list modal opens
	clickFirstStatusPage: clickable(SELECTORS.STATUS_PAGE_LIST_ITEM),
	// Selects the first disruption inside the disruption list modal (post-update flow)
	clickFirstDisruptionInList: clickable(SELECTORS.DISRUPTION_LIST_MODAL_CARD),

	associatedSMNameText: text(SELECTORS.ASSOCIATED_SM_NAME),
	associatedSMPublishInfoText: text(SELECTORS.ASSOCIATED_SM_PUBLISH_INFO),
	publishMsgText: text(SELECTORS.PUBLISH_MSG),
});