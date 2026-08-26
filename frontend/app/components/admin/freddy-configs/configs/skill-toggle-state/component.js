import FreddyConfigsStateComponent from '../state/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { FREDDY_AGENT_SKILL_STATES, SKILL_BANNER_MESSAGE, LEARN_MORE_SKILL_SETTING } from 'freshservice/constants/admin/assignment-policies';

/**
 * FreddyConfigsSkillToggleStateComponent
 * 
 * This component manages the toggle state for the Skills feature in Freddy Configs.
 * It provides an interface for enabling/disabling agent skills functionality
 * with the following key capabilities:
 * 
 * 1. MIGRATION STATE AWARENESS:
 *    - Monitors skill identification progress (IN_PROGRESS, COMPLETED, NOT_ELIGIBLE)
 *    - Disables toggle during skill migration to prevent conflicts
 *    - Shows appropriate banner messages based on current state
 * 
 * 2. CONFIRMATION FLOW:
 *    - Requires user confirmation before enabling skills.
 *    - Allows direct disable without confirmation.
 *    - Handles modal state management and user interactions
 *  
 * 3. STATE MANAGEMENT:
 *    - Tracks UI toggle value separately from actual toggle state
 *    - Manages confirmation modal visibility
 *    - Handles disable states during operations
 * 
 * This component extends FreddyConfigsStateComponent to inherit base toggle
 * functionality while adding skill-specific migration awareness and confirmation flows.
 */
export default class FreddyConfigsSkillToggleStateComponent extends FreddyConfigsStateComponent {
	@service currentAccount;
	@service intl;

	@tracked showConfirmationModal = false;
	@tracked uiToggleValue = this.isToggled;
	@tracked disableOnConfirmation = false;

	get isMigrationInProgress() {
		return this.currentAccount.freddyAgentSkillState === FREDDY_AGENT_SKILL_STATES.IN_PROGRESS 
			&& this.currentAccount.isFreddyAgentSkillEnabled === true;
	}

	get currentToggleValue() {
		return this.uiToggleValue;
	}

	get configContainerClass() {
		let className = "skill-config-container";
		return this.isDeactivated ? `${className} disabled-config` : className;
	}

	get disableToggle() {
		return this.isMigrationInProgress || this.disableOnConfirmation;
	}

	get displayInfo() {
		if (!this.updateConfig.isRunning && this.toggleState) {
			if (this.isMigrationInProgress || this.currentAccount.freddyAgentSkillState === FREDDY_AGENT_SKILL_STATES.IN_PROGRESS) {
				return this.intl.t(SKILL_BANNER_MESSAGE.IN_PROGRESS, { learnMoreLink: LEARN_MORE_SKILL_SETTING });
			} else if (this.currentAccount.freddyAgentSkillState === FREDDY_AGENT_SKILL_STATES.NOT_ELIGIBLE) {
				return this.intl.t(SKILL_BANNER_MESSAGE.NOT_ELIGIBLE_ADMIN_PAGE);
			}
		}
		return null;
	}

	@action
	onToggle(value) {
		if (value) {
			this.uiToggleValue = value;
			this.showConfirmationModal = true;
			return;
		}
		this.uiToggleValue = value;
		super.onToggle(value);
	}

	@action
	closeConfirmModal() {
		this.uiToggleValue = this.toggleState;
		this.showConfirmationModal = false;
	}

	@action
	onConfirmEnable() {
		this.showConfirmationModal = false;
		this.updateConfig.perform(true);
		this.disableOnConfirmation = this.uiToggleValue = this.toggleState = true;
	}

	onUpdateFail(error) {
		super.onUpdateFail(error);
		this.uiToggleValue = this.toggleState;
		this.disableOnConfirmation = false;
	}
}