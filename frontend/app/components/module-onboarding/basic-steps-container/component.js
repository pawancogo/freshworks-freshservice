import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class BasicStepsContainerComponent extends Component {
	@service currentAccount;
	@service currentUser;

	get canInviteAgents() {
		return (
			!this.currentAccount.accountData?.im_sandbox &&
			!this.currentAccount.isSandbox &&
			this.currentAccount.subscription.account_in_trail &&
			this.currentUser.hasAbility('manage_agents')
		);
	}

	// TODO [CLEANUP_CLASSIC_UI]: Remove this getter after DEW rollout
	get showAgentPortalCustomizationStep() {
		return window.portalPrefsCache.newDewSignUp === 'true';
	}

	get customizeAgentPortalHref() {
		return '/account/portal-preference';
	}

}
