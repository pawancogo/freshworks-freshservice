import { create, text, isVisible, clickable, collection, attribute } from 'ember-cli-page-object';

export default create({
	isEsignProviderDropdownVisible: isVisible('[data-test-id="esign-provider-select-dropdown"]'),
	esignProviderSelectedOptionText: text('[data-test-id="esign-provider-select-dropdown"] .ember-power-select-selected-item .option-name'),
	isCreditUsageSection: {
		scope: '.default-esign-credits-usage-container [data-test-id="ui-accordion-trigger"]',
		isExpanded: attribute('aria-expanded')
	},
	esignMeteringLeftUnits: text('[data-test-id="left-units-usage"]'),
	nonInstalledApps: collection('[data-test-id="non-installed-apps"] li.esign-app', {
		installButton: clickable('[data-test-id="install-button"]')
	}),
	installedApps: collection('[data-test-id="installed-apps"] li.esign-app', {
		isSettingsButtonVisible: isVisible('[data-test-id="settings-button"]'),
		isUpdateButtonVisible: isVisible('[data-test-id="update-button"]'),
		isWhatsNewButtonVisible: isVisible('[data-test-id="whats-new-button"]'),
		whatsNewButton: clickable('[data-test-id="whats-new-button"]'),
	}),
	isEsignAppModalVisible: isVisible('.esign-app-modal'),
	isWhatsNewModalVisible: isVisible('.whats-new-modal'),
	whatsNewModalUpdateBtn: clickable('.whats-new-modal [data-test-id="modal-submit"]'),
	isAppUpdateNoteVisible: isVisible('[data-test-id="app-update-note"]'),
	esignProviderDropdownTrigger: clickable('[data-test-id="esign-provider-select-dropdown"] .ember-basic-dropdown-trigger'),
	selectCustomAppFirstOption: clickable('[data-test-id="esign-provider-select-dropdown"] [data-option-index="1.0"]'),
	isProviderConfirmModalVisible: isVisible('.provider-change-confirm-modal'),
	providerChangeCancelBtn: clickable('.provider-change-confirm-modal [data-test-id="modal-cancel"]'),
	providerChangeConfirmBtn: clickable('.provider-change-confirm-modal [data-test-id="modal-submit"]'),
	isEsignProviderEmptyStateVisible: isVisible('[data-test-id="no-esign-provider-option"]'),
	isEsignProviderErrorAlertVisible: isVisible('.esign-provider-error-alert'),
	purchaseCreditsText: text('[data-test-id="purchase-credits"]'),
	viewUsageBtn: clickable('#view-usage-btn'),
	esignMeteringModalVisible: isVisible('.esign-metering-modal'),
	closeUsageModalBtn: clickable('[data-test-id="cancel-btn"]')
});
