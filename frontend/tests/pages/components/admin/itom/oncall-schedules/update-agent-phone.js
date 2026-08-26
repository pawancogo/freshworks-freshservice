import { clickable, create, isVisible, collection, fillable } from 'ember-cli-page-object';

const SELECTORS = {
	UPDATE_AGENT_PH_CONTAINER: '.update-agent-ph-container',
	AGENT_DOWNLOAD_LINK: "[data-test-id='agent_test_download_link']",
	REQUESTER_DOWNLOAD_LINK: "[data-test-id='req_test_download_link']",
	SUBMIT_BTN: '[data-test-id="modal-submit"]',
	CANCEL_BTN: '[data-test-id="modal-cancel"]',
	AGENT_LIST: '.agent-list',
	ADD_COUNTRY_EXT_DD_CHOICE: '.ember-basic-dropdown .ember-power-select-trigger',
	ADD_COUNTRY_EXT_CHOICE_SELECT: '.ember-basic-dropdown .ember-basic-dropdown-content-wormhole-origin .ember-basic-dropdown-content [data-option-index="4"]',
	AGENT_PHONE_NUMBER_TEXT: '.ember-text-field',
	PHONE_NUMBER: '.fs-phone-number',
	COUNTRY_DROPDOWN: '.ember-basic-dropdown .ember-view',
	PHONE_NUMBER_FIELD:
		'.ph-container input:not(.ember-power-select-search-input)',
	ERROR_TEXT: '.error-text',
	ALERT_BANNER: '[data-test-id="fs-alert-id"]'
};

export default create({
	exists: isVisible(SELECTORS.UPDATE_AGENT_PH_CONTAINER),
	hasAgentLink: isVisible(SELECTORS.AGENT_DOWNLOAD_LINK),
	hasRequesterLink: isVisible(SELECTORS.REQUESTER_DOWNLOAD_LINK),
	clickAgentCsvLink: clickable(SELECTORS.AGENT_DOWNLOAD_LINK),
	clickRequesterCsvLink: clickable(SELECTORS.REQUESTER_DOWNLOAD_LINK),
	actions: {
		save: clickable(SELECTORS.SUBMIT_BTN),
		cancel: clickable(SELECTORS.CANCEL_BTN),
	},
	agentList: collection(SELECTORS.AGENT_LIST, {
		phoneNumberContainer: collection(SELECTORS.PHONE_NUMBER, {
			openCountryCodeDropdown: clickable(SELECTORS.ADD_COUNTRY_EXT_DD_CHOICE),
			selectCountryCode: clickable(SELECTORS.ADD_COUNTRY_EXT_CHOICE_SELECT),
			fillPhoneNumber: fillable(SELECTORS.AGENT_PHONE_NUMBER_TEXT)
		})
	}),
	phoneNumberCompExists: isVisible(SELECTORS.PHONE_NUMBER),
	countryExtExists: isVisible(SELECTORS.COUNTRY_DROPDOWN),
	numberFieldExists: isVisible(SELECTORS.PHONE_NUMBER_FIELD),
	isErrorMsgVisible: isVisible(SELECTORS.ERROR_TEXT),
	isAlertBannerVisible: isVisible(SELECTORS.ALERT_BANNER)
});
