import {
		create, isVisible, property, count, text, clickable
	} from 'ember-cli-page-object';
import { triggerEvent } from '@ember/test-helpers';

const SELECTORS = {
		'FREDDY_CONFIGS': '[data-test-id="freddy-configs"]',
		'PARENT_CONFIG_PANEL': '[data-test-id="config-panel"]',
		'PARENT_CONFIG_STATE': '[data-test-id="parent-config"] [data-test-id="config-state"]',
		'CONFIG_STATE': '[data-test-id="config-state"]',
		'COMING_SOON_STATE': '[data-test-id="coming-soon-state"]',
		'STATIC_ENABLED_STATE': '[data-test-id="static-enabled-state"]',
		'TOGGLE_STATE': '[data-test-checkbox]',
		'SUB_CONFIG': '[data-test-id="sub-config"]',
		'ADDITIONAL_CONFIG': '[data-test-id="additional-config"]',
		'BETA_TAG': '[data-test-id="beta-tag"]',
		'SETUP_VA_MESSAGE': '.conversational-support-va-warning',
		'AI_AGENT_STUDIO_CONFLICT_MESSAGE': '.conversational-support-ai-agent-conflict',
		'AI_AGENT_PARTIAL_DEPLOY_MESSAGE': '.conversational-support-ai-agent-partial-deploy',
		'SUPPORT_PORTAL_AI_AGENT_CONFLICT_MESSAGE': '.support-portal-ai-agent-conflict',
		'BUY_FREDDY_ADDON': '.purchase-freddy-addon-banner',
		'TOOLTIP': '.config-info-tooltip[aria-hidden="false"] .tooltip-inner',
		'FREDDY_SKILL_CONFIRMATION_MODAL': '.freddy-skill-confirmation-modal',
		'VIRTUAL_AGENT_PORTAL_MODAL': '.freddy-virtual-agent-portal-confirmation-modal',
		'VA_MODAL_CLOSE_BUTTON': '[data-test-id="fs-alert-close"]',
		'VA_MODAL_SPECIFIC_USERS_BUTTON': '[data-test-id="specific-test-users-btn"]',
		'VA_MODAL_EVERYONE_BUTTON': '[data-test-id="everyone-organization-btn"]',
		'MIGRATION_MESSAGE': '.conversational-support-va-warning',
		'NOT_ELIGIBLE_MESSAGE': '.conversational-support-va-warning'
}

export default create({
	freddyConfigs:{
		scope: SELECTORS.FREDDY_CONFIGS,
		isVisible: isVisible(),
		parentConfigPanelsCount: count(SELECTORS.PARENT_CONFIG_PANEL),
	},
	parentConfigPanel:{
		scope: SELECTORS.PARENT_CONFIG_PANEL,
		isVisible: isVisible(),
		isConfigStateVisible: isVisible(SELECTORS.PARENT_CONFIG_STATE),
		subConfigsCount: count(SELECTORS.SUB_CONFIG),
		isBetaTagVisible: isVisible(SELECTORS.BETA_TAG)
	},
	configState:{
		scope: SELECTORS.CONFIG_STATE,
		isVisible: isVisible(),
		isComingSoonVisible: isVisible(SELECTORS.COMING_SOON_STATE),
		isStaticEnabledStateVisible: isVisible(SELECTORS.STATIC_ENABLED_STATE),
		isToggleVisible: isVisible(SELECTORS.TOGGLE_STATE),
		isToggleDisabled: property('disabled', SELECTORS.TOGGLE_STATE),
		isToggledOn: property('checked', SELECTORS.TOGGLE_STATE),
		clickToggleButton: clickable(SELECTORS.TOGGLE_STATE),
		async hoverConfigState() {
			await triggerEvent(SELECTORS.CONFIG_STATE, 'mouseenter');
		},
	},
	subConfigs:{
		scope: SELECTORS.SUB_CONFIG,
		isAdditionalConfigVisible: isVisible(SELECTORS.ADDITIONAL_CONFIG)
	},
	additionalConfigs:{
		isSetupVAMessageVisible: isVisible(SELECTORS.SETUP_VA_MESSAGE),
		isAiAgentStudioConflictMessageVisible: isVisible(SELECTORS.AI_AGENT_STUDIO_CONFLICT_MESSAGE),
		isPartialAiAgentDeploymentMessageVisible: isVisible(SELECTORS.AI_AGENT_PARTIAL_DEPLOY_MESSAGE),
		partialAiAgentDeploymentMessageText: text(SELECTORS.AI_AGENT_PARTIAL_DEPLOY_MESSAGE),
		isSupportPortalAiAgentConflictMessageVisible: isVisible(SELECTORS.SUPPORT_PORTAL_AI_AGENT_CONFLICT_MESSAGE),
		supportPortalAiAgentConflictMessageText: text(SELECTORS.SUPPORT_PORTAL_AI_AGENT_CONFLICT_MESSAGE)
	},
	isBuyFreddyAddonVisible: isVisible(SELECTORS.BUY_FREDDY_ADDON),
	tooltipText: text(SELECTORS.TOOLTIP),
	isConfirmationModalVisible: isVisible(SELECTORS.FREDDY_SKILL_CONFIRMATION_MODAL),
    isMigrationMessageVisible: isVisible(SELECTORS.MIGRATION_MESSAGE),
    isNotEligibleMessageVisible: isVisible(SELECTORS.NOT_ELIGIBLE_MESSAGE),
    
	virtualAgentPortalModal: {
		scope: SELECTORS.VIRTUAL_AGENT_PORTAL_MODAL,
		isVisible: isVisible(),
		closeModal: clickable(SELECTORS.VA_MODAL_CLOSE_BUTTON),
		clickSpecificUsersButton: clickable(SELECTORS.VA_MODAL_SPECIFIC_USERS_BUTTON),
		clickEveryoneButton: clickable(SELECTORS.VA_MODAL_EVERYONE_BUTTON),
		isSpecificUsersButtonVisible: isVisible(SELECTORS.VA_MODAL_SPECIFIC_USERS_BUTTON),
		isEveryoneButtonVisible: isVisible(SELECTORS.VA_MODAL_EVERYONE_BUTTON),
		isCloseButtonVisible: isVisible(SELECTORS.VA_MODAL_CLOSE_BUTTON)
	}
});
