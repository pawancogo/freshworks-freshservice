import {
  create, isVisible, collection, text, clickable, attribute, property
} from 'ember-cli-page-object';

const SELECTORS = {
	'SERVICEBOT_APP': '[data-test-id="servicebot-app"]',
	'KEY_FEATURES': '[data-test-id="servicebot-key-features"]',
	'PLAN_FEATURES': '[data-test-id="plan-features"]',
	'PLAN_TITLE': '[data-test-id="plan-title"]',
	'FEATURE': '[data-test-id="feature-info"]',
	'CURRENT_PLAN_BADGE': '[data-test-id="curent-plan-badge"]',
	'APP_INSTALL_BTN': '[data-test-id="app-install-button"]',
	'MODAL_CANCEL_BTN': '[data-test-id="modal-cancel"]',
	'MODAL_SUBMIT_BTN': '[data-test-id="modal-submit"]',
	'CONFIG_CARD': '[data-test-id$="-config-card"]',
	'TOGGLE_STATE': '[data-test-checkbox]',
	'ACTIVE_BY_DEFAULT_STATE': '[data-test-id="active-by-default"]'
}

export default create({
	isVisible: isVisible(SELECTORS.SERVICEBOT_APP),
	appInstallBtn:{
		scope: SELECTORS.APP_INSTALL_BTN,
		isVisible: isVisible(),
		click: clickable()
	},
	keyFeatures: {
		isVisible: isVisible(SELECTORS.KEY_FEATURES),
		isFeaturesVisible: isVisible(SELECTORS.PLAN_FEATURES),
		listedPlans: collection(SELECTORS.PLAN_FEATURES, {
			title: text(SELECTORS.PLAN_TITLE),
			isCurrentPlanBadgeVisible: isVisible(SELECTORS.CURRENT_PLAN_BADGE),
			features: collection(SELECTORS.FEATURE)
		})
	},
	maxPlan:{
		features: collection(SELECTORS.FEATURE),
		isTitleVisible: isVisible(SELECTORS.PLAN_TITLE),
		isCurrentPlanBadgeVisible: isVisible(SELECTORS.CURRENT_PLAN_BADGE)
	},
	configCard:{
		scope: SELECTORS.CONFIG_CARD,
		isVisible: isVisible(),
		isActiveStateVisible: isVisible(SELECTORS.ACTIVE_BY_DEFAULT_STATE),
		toggleBtn:{
			scope: SELECTORS.TOGGLE_STATE,
			isVisible: isVisible(),
			isToggledOn: property('checked'),
			click: clickable()
		}
	}
});
