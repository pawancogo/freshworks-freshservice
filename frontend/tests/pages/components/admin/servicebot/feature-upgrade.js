import {
	create, isVisible, clickable, text
  } from 'ember-cli-page-object';

const SELECTORS = {
		'FEATURE_UPGRADE_CARD': '[data-test-id="feature-upgrade-card"]',
		'FEATURE_DOWNGRADE_CARD': '[data-test-id="feature-downgrade-card"]',
		'FEATURE_UPGRADE_BUTTON': '[data-test-id="feature-upgrade-button"]',
		'FEATURE_DOWNGRADE_BUTTON': '[data-test-id="feature-downgrade-button"]',
		'VA_UPGRADE_SUCCESS_MODAL': '[data-test-id="va-upgrade-success-modal"]',
		'VA_DOWNGRADE_CONFIRMATION_MODAL': '[data-test-id="va-downgrade-confirmation-modal"]',
		'VA_DOWNGRADE_SUBMIT_BUTTON': '[data-test-id="modal-submit"]',
		'VA_UPGRADE_SUCCESS_DESC': '[data-test-id="va-upgrade-success-desc"]',
}

export default create({
	upgradeCard:{
		scope: SELECTORS.FEATURE_UPGRADE_CARD,
		isVisible: isVisible()
	},
	updateButton: {
		scope: SELECTORS.FEATURE_UPGRADE_BUTTON,
		isVisible: isVisible(),
		click: clickable()
	},
	downgradeCard:{
		scope: SELECTORS.FEATURE_DOWNGRADE_CARD,
		isVisible: isVisible()
	},
	downgradeButton: {
		scope: SELECTORS.FEATURE_DOWNGRADE_BUTTON,
		isVisible: isVisible(),
		click: clickable()
	},
	vaUpgradeSuccessModal:{
		scope: SELECTORS.VA_UPGRADE_SUCCESS_MODAL,
		isVisible: isVisible()
	},
	vaUpgradeSuccessDesc: {
		scope: SELECTORS.VA_UPGRADE_SUCCESS_DESC,
		text: text()
	},
	vaDowngradeConfirmationModal:{
		scope: SELECTORS.VA_DOWNGRADE_CONFIRMATION_MODAL,
		isVisible: isVisible()
	},
	sumbitButton: {
		scope: SELECTORS.VA_DOWNGRADE_SUBMIT_BUTTON,
		isVisible: isVisible(),
		click: clickable()
	}
});
