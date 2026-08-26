import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';

export default class UIComponentsRuleConditions extends Component {
	@service currentAccount;
	@service intl;

    get isModernPage() {
        return window.mode === 'modern-ui';
    }

	get sandboxAccount(){
		return this.currentAccount.accountData.sandbox_account || this.currentAccount.accountData.im_sandbox;
	}

	get freddyCopilotBuyMoreLicenseText() {
		if(this.sandboxAccount){
			return htmlSafe(this.intl.t('fs.workspaces.freddy_copilot_ai_all_used_licenses', {
				total_license_count: this.currentAccount.freddyCopilotLicenseCount}));
		}
		return htmlSafe(this.intl.t('fs.workspaces.freddy_ai_all_used_licenses', {
			total_license_count: this.currentAccount.freddyCopilotLicenseCount,
			subscription_url: this.currentAccount.subscription.subscription_url
		}));
	}
}
