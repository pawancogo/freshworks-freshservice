import {
    create,
    text,
    isVisible,
	hasClass
} from "ember-cli-page-object";

// Selectors
const SELECTORS = {
	ALERT_INTELLIGENCE_TITLE: "[data-test-id='alert-intelligence-title']",
    ALERT_INTELLIGENCE_CONTENT: "[data-test-id='alert-intelligence-content']",
	ALERT_INTELLIGENCE_TOGGLE: "[data-test-id='alert-intelligence-toggle']",
	ALERT_INTELLIGENCE_NON_ELIGIBLE_HEADER: "[data-test-id='non-eligible-header']",
	CHANGE_PRIORITY: "[data-test-id='toggle-change-priority']",
	REOPEN_INCIDENT: "[data-test-id='toggle-reopen-incident']",
	AUTOMATION_SETTINGS_HEADER: "[data-test-id='automation-settings-header']"
}

export default create({
	titleText: text(SELECTORS.ALERT_INTELLIGENCE_TITLE),
	contentText: text(SELECTORS.ALERT_INTELLIGENCE_CONTENT),
	toggleBtn: text(SELECTORS.ALERT_INTELLIGENCE_TOGGLE),
	disabledChangePriority: hasClass("disabled", SELECTORS.CHANGE_PRIORITY),
	disabledReopenIncidents: hasClass("disabled", SELECTORS.REOPEN_INCIDENT),
	isAutomationSettingsEnabled: isVisible(SELECTORS.AUTOMATION_SETTINGS_HEADER),
	nonEligibleHeader: text(SELECTORS.ALERT_INTELLIGENCE_NON_ELIGIBLE_HEADER),
	toggleVisible: isVisible(SELECTORS.ALERT_INTELLIGENCE_TOGGLE),
	isAlertIntelligenceBtnDisabled:  hasClass('alert-disabled', SELECTORS.ALERT_INTELLIGENCE_TOGGLE)
});