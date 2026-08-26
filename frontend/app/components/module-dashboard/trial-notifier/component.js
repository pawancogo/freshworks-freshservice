import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';

export default class TrailNotifier extends Component {
	@service currentAccount;
	@service currentUser;
	@service intl;
	@service flashMessages;

	CONTACT_NUMBER = "+1 (866) 832-3090";
	EMAIL = "sales@freshservice.com";

	get sandboxAccount() {
		return this.currentAccount.accountData.sandbox_account || this.currentAccount.accountData.im_sandbox;
	}

	get isTrial() {
		return this.currentAccount.subscription.account_in_trail;
	}

	get isTrialExpired() {
		return this.currentAccount.subscription.trial_expired;
	}

	get trialDays() {
		return this.currentAccount.subscription.trial_days;
	}

	get subscriptionUrl() {
		return this.currentAccount.subscription.subscription_url;
	}

	get showTrialWidget() {
		return (this.isTrial || this.isTrialExpired) && this.trialDays < this.currentAccount.subscription.default_trail_notifier_days;
	}

	get showTrialActions() {
		return this.currentUser.hasAbility('manage_account') || this.currentUser.hasAbility('view_admin');
	}

	get isSubscriptionCreationFailed(){
		return this.currentAccount.isSubscriptionCreationFailed;
	}

	@action
	openFreshChat() {
		if (window.fcWidget) {
			window.fcWidget.open();
		}
	}

	@action
	linkHandler(event) {
		let preventLink = false;
		if (!this.currentUser.hasActiveFreshId) {
			this.flashMessages.danger(this.intl.t('subscription.error.user_inactive'));
			preventLink = true;
		} else if(!this.currentAccount.subscription.ubx_subscription_id) {
			this.flashMessages.danger(this.intl.t('subscription.error.subscription_not_available'));
			preventLink = true;
		}
		if (preventLink) event.preventDefault();
	}

}
