import { create, isVisible, text, clickable } from 'ember-cli-page-object';

const TRANSLATE_SELECTORS = {
	BADGE               : '.full-page-translate-badge',
	BADGE_ICON          : '.full-page-translate-badge .multilingual-icon',
	BTN_TICKET_HEADER   : '#ticket-translate-btn-container button[data-test-id="btn-translate-full-page"]',
	HEADER_CTA          : '#ticket-translate-btn-container .full-page-cta-btn-container',
	TRANSLATE_CONTAINER : '.freddy-translate-content-container',
	TRANSLATE_BTN			  : 'button.freddy-translate-button',
	IN_PROGRESS_BTN			: 'button.freddy-translate-button.in-progress',
	ERROR_CONTAINER     : '.freddy-translate-button.error',
	ERROR_MESSAGE       : '.freddy-translate-button.error .translate-error-info > span:first-child',
	RETRY_BTN           : 'button[data-test-id="btn-retry-translation"]',
	FULL_PAGE_BADGE_RETRY : 'button.full-page-badge-retry',
	SETTINGS_BUTTON			: 'button.btn-auto-translate-settings',
	SETTINGS_POPUP			:	'.auto-translate-popover',
	MANUAL_TRANSLATE_RADIO : 'input.manual-translate-radio',
	SAVE_BUTTON					:	'.auto-translate-action-footer .btn-primary',
	CANCEL_BUTTON				:	'.auto-translate-action-footer .btn-cancel-settings',

	// New improved-UX (Translation Toolbar / Preferences popover) selectors.
	TRANSLATION_TOOLBAR_WRAPPER : '[data-test-id="translation-toolbar-wrapper"]',
	TRANSLATION_TOOLBAR         : '[data-test-id="translation-toolbar"]',
	TRANSLATION_TOOLBAR_LOADING : '[data-test-id="translation-toolbar-loading"]',
	TRANSLATION_TOOLBAR_ERROR   : '[data-test-id="translation-toolbar-error"]',
	TRANSLATION_TOOLBAR_LANG    : '[data-test-id="translation-toolbar-lang"]',
	TRANSLATION_TOOLBAR_DETECTED: '[data-test-id="translation-toolbar-detected"]',
	TRANSLATE_FULL_PAGE_BTN     : 'button[data-test-id="btn-translate-full-page"]',
	EDIT_TRANSLATION_LANG_BTN   : 'button[data-test-id="btn-edit-translation-language"]',
	TRANSLATION_PREFERENCES     : '[data-test-id="translation-preferences"]',
	CHANGE_TRANSLATION_LANG_BTN : 'button[data-test-id="header-change-translation-language"]',
	AGENT_LANGUAGE_LABEL        : '[data-test-id="header-agent-language"]',
	SETTINGS_EMBED              : '[data-test-id="translation-settings-embed"]',
	PREF_AUTO                   : '[data-test-id="translation-preference-auto"]',
	PREF_MANUAL                 : '[data-test-id="translation-preference-manual"]',
	TAB_SENTINEL                : '[data-test-id="translation-preferences-tab-sentinel"]'
}

const FreddyTranslatorObj = create({
	isBadgeIconVisible: isVisible(TRANSLATE_SELECTORS.BADGE_ICON),
	isHeaderBtnVisible: isVisible(TRANSLATE_SELECTORS.BTN_TICKET_HEADER),
	headerBtnText : text(TRANSLATE_SELECTORS.HEADER_CTA),
	clickHeaderBtn: clickable(TRANSLATE_SELECTORS.BTN_TICKET_HEADER),
	isTranslationInProgressVisible: isVisible(TRANSLATE_SELECTORS.IN_PROGRESS_BTN),

	contentText: text(TRANSLATE_SELECTORS.TRANSLATE_CONTAINER),
	isTranslateBtnVisible: isVisible(TRANSLATE_SELECTORS.TRANSLATE_BTN),
	clickTranslateButton: clickable(TRANSLATE_SELECTORS.TRANSLATE_BTN),
	isRetryBtnVisible: isVisible(TRANSLATE_SELECTORS.RETRY_BTN),
	clickRetryButton: clickable(TRANSLATE_SELECTORS.RETRY_BTN),
	errorMessage: text(TRANSLATE_SELECTORS.ERROR_MESSAGE),
	translateBtnText: text(TRANSLATE_SELECTORS.TRANSLATE_BTN),
	isFullPageRetryVisible: isVisible(TRANSLATE_SELECTORS.FULL_PAGE_BADGE_RETRY),
	clickFullPageRetryButton: clickable(TRANSLATE_SELECTORS.FULL_PAGE_BADGE_RETRY),
	isSettingsButtonVisible: isVisible(TRANSLATE_SELECTORS.SETTINGS_BUTTON),
	clickSettingsButton: clickable(TRANSLATE_SELECTORS.SETTINGS_BUTTON),
	isSettingsPopupVisible: isVisible(TRANSLATE_SELECTORS.SETTINGS_POPUP),
	clickManualTranslateRadio: clickable(TRANSLATE_SELECTORS.MANUAL_TRANSLATE_RADIO),
	clickSaveButton: clickable(TRANSLATE_SELECTORS.SAVE_BUTTON),
	clickCancelButton: clickable(TRANSLATE_SELECTORS.CANCEL_BUTTON),

	isToolbarVisible            : isVisible(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR),
	isToolbarLoadingVisible     : isVisible(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR_LOADING),
	isToolbarErrorVisible       : isVisible(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR_ERROR),
	isToolbarDetectedVisible    : isVisible(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR_DETECTED),
	toolbarLangText             : text(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR_LANG),
	toolbarDetectedText         : text(TRANSLATE_SELECTORS.TRANSLATION_TOOLBAR_DETECTED),
	isTranslateFullPageBtnVisible: isVisible(TRANSLATE_SELECTORS.TRANSLATE_FULL_PAGE_BTN),
	translateFullPageBtnText    : text(TRANSLATE_SELECTORS.TRANSLATE_FULL_PAGE_BTN),
	clickTranslateFullPageBtn   : clickable(TRANSLATE_SELECTORS.TRANSLATE_FULL_PAGE_BTN),
	isEditTranslationLangVisible: isVisible(TRANSLATE_SELECTORS.EDIT_TRANSLATION_LANG_BTN),
	clickEditTranslationLang    : clickable(TRANSLATE_SELECTORS.EDIT_TRANSLATION_LANG_BTN),
	isPreferencesVisible        : isVisible(TRANSLATE_SELECTORS.TRANSLATION_PREFERENCES),
	clickChangeTranslationLang  : clickable(TRANSLATE_SELECTORS.CHANGE_TRANSLATION_LANG_BTN),
	changeTranslationLangText   : text(TRANSLATE_SELECTORS.CHANGE_TRANSLATION_LANG_BTN),
	agentLanguageText           : text(TRANSLATE_SELECTORS.AGENT_LANGUAGE_LABEL),
	isSettingsEmbedVisible      : isVisible(TRANSLATE_SELECTORS.SETTINGS_EMBED),
	clickPrefAuto               : clickable(TRANSLATE_SELECTORS.PREF_AUTO),
	clickPrefManual             : clickable(TRANSLATE_SELECTORS.PREF_MANUAL)
});

export {
	TRANSLATE_SELECTORS,
	FreddyTranslatorObj
}
