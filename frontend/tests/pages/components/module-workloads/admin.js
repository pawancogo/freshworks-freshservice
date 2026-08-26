import { clickable, isHidden, text, fillable, collection, create, isPresent, attribute, count } from 'ember-cli-page-object';

export default create({
	settingsHeader: isPresent('[data-test-id="wlm-settings-header"]'),
	learnMoreLink: attribute('href', '.learn-more'),
	infoCard: isPresent('[data-test-id="wlm-settings-info-card"]'),
	allocationSettings: isPresent('[data-test-id="wlm-settings-allocations-section"]'),
	lowWorkloadCard: isPresent('[data-test-id="low-workload-card"]'),
	highWorkloadCard: isPresent('[data-test-id="high-workload-card"]'),
	optimalWorkloadCard: isPresent('[data-test-id="optimal-workload-card"]'),
	optimalWorkloadCardHidden: isHidden('[data-test-id="optimal-workload-card"]'),
	formFieldsInclusive: text('[formserv-field-name="allocationLevels.low_workload.inclusive"] .ember-power-select-selected-item'),
	formFieldsLowWorkloadInclusiveClickable: clickable('[formserv-field-name="allocationLevels.low_workload.inclusive"] .ember-power-select-selected-item'),
	lowWorkloadPercentFieldValue: collection('[formserv-field-name="allocationLevels.low_workload.percentage"] input', {
		fillIn: fillable('input')
	}),
	highWorkloadPercentFieldValue: collection('[formserv-field-name="allocationLevels.high_workload.percentage"] input'),
	formFieldsHighWorkloadInclusive: text('[formserv-field-name="allocationLevels.high_workload.inclusive"] .ember-power-select-selected-item'),
	formFieldsHighWorkloadInclusiveClickable: clickable('[formserv-field-name="allocationLevels.high_workload.inclusive"] .ember-power-select-selected-item'),
	lowWorkloadPercent: collection('[formserv-field-name="allocationLevels.low_workload.percentage"]', {
		fillIn: fillable('input')
	}),
	highWorkloadPercent: collection('[formserv-field-name="allocationLevels.high_workload.percentage"]', {
		fillIn: fillable('input')
	}),
	saveButton: isPresent('[data-test-id="wlm-settings-save"]'),
	cancelButton: isPresent('[data-test-id="wlm-settings-cancel"]'),
	saveButtonClickable: clickable('[data-test-id="wlm-settings-save"]'),
	cancelButtonClickable: clickable('[data-test-id="wlm-settings-cancel"]'),
	adminRolesSection: isPresent('[data-test-id="wlm-settings-roles-section"]'),
	adminRolesLink: attribute('href', '.admin-roles-settings-btn'),
	adminRolesLinkClickable: clickable('.admin-roles-settings-btn'),
	adminFeatureOffImage: attribute('src', '[data-test-id="wlm-banner-image"]'),
	adminWorkloadTitleText: text('[data-test-id="wlm-admin-workload-title"]'),
	adminWorkloadMainContent1: text('[data-test-id="wlm-admin-workload-content-0"]'),
	adminWorkloadMainContent2: text('[data-test-id="wlm-admin-workload-content-1"]'),
	adminWorkloadTabsCount: count('.tabs__item'),
	assignedWorkTab: clickable('.assigned-work-tab'),
	trackWorkloadTab: clickable('.track-workload-tab'),
	balanceWorkloadTab: clickable('.balance-workload-tab'),
	tabSelectedText1: text('[data-test-id="carousel-tab-heading-0"]'),
	tabSelectedText2: text('[data-test-id="carousel-tab-heading-1"]'),
	tabSelectedText3: text('[data-test-id="carousel-tab-heading-2"]'),
	tabNavigationNext: clickable('.tab-navigation-next'),
	tabNavigationPrev: clickable('.tab-navigation-prev'),
	enableButton: clickable('[data-test-id="wlm-settings-enable"]'),
	disableButton: clickable('[data-test-id="wlm-settings-disable"]'),
	featureDisablePopupCancelButton: clickable('[data-test-id="cancel-disable-button"]'),
	featurePopupCancelButton: clickable('[data-test-id="cancel-enable-button"]'),
	rolesAndPermissionsTab: clickable('[data-test-id="roles_permissions"]'),
	overviewPopupClickable: clickable('[data-test-id="wlm-overview-trigger"]'),
	overviewPopupCloseClickable: clickable('.wlm-overview-close'),
	rolesAndPermissions: attribute('class', '[data-test-id="roles_permissions"]'),
	overviewTitleText: text('#modal-title'),
	overviewPopupExists: isPresent('.wlm-overview-popup'),
	errorBannerExists: isPresent('.alert-danger'),
	planningDatesSection: isPresent('[data-test-id="planning_dates"]')
});
