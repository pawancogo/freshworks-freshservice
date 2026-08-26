import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { SKILL_BANNER_MESSAGE, FREDDY_AGENT_SKILL_STATES, LEARN_MORE_SKILL_SETTING } from 'freshservice/constants/admin/assignment-policies';


export default class AdminAssignmentPoliciesSettingComponentsSkillSettingComponent extends Component {
	@tracked bannerMessage;
	@tracked showFreddySettingLink;

	@service currentAccount;
	@service currentUser;
	@service intl;
	@service router;

	constructor() {
		super(...arguments);
		this.setBannerMessage();
	}

	get canPerformAdminTask() {
		return this.currentUser.hasAbility('admin_tasks');
	}

	get isFreddyAgentSkillEnabled() {
		return this.currentAccount.isFreddyAgentSkillEnabled;
	}

	get disableSkillToggle() {
		return (!this.currentAccount.isAgentSkillDataConfigured || this.args.disableToggle);
	}

	get freddyAgentSkillState() {
		return this.currentAccount.freddyAgentSkillState;
	}

	get freddySettingsUrl() {
		return this.router.urlFor('admin.freddy-features');
	}

	@action
	setBannerMessage() {
		// Set default state and link behavior 
		let skillBannerState= this.canPerformAdminTask ? 'GLOBAL_ADMIN': 'OTHER'; 
		this.showFreddySettingLink = this.canPerformAdminTask; 
		// Override if Freddy skill is enabled 
		if (this.isFreddyAgentSkillEnabled) { 
			if (this.freddyAgentSkillState === FREDDY_AGENT_SKILL_STATES.COMPLETED) {
				return;
			} 
			skillBannerState = this.freddyAgentSkillState; 
			this.showFreddySettingLink = false; 
		} 
		this.bannerMessage = this.intl.t(SKILL_BANNER_MESSAGE[skillBannerState], { learnMoreLink: LEARN_MORE_SKILL_SETTING }); 
	}
}
