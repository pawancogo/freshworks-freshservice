import Service, { inject as service } from '@ember/service';

export default class PersonalizedOnboardingService extends Service {
	@service fetch;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service intl;

	async saveOnboardingProgress(param) {
		try {
			const requestURL = 'getting-started/account/save-progress';
			const options = {
				method: 'POST',
				body: param
			};
			const response = await this.fetch.request(requestURL, options);
			if (response.success) {
				return response.success;
			}
			else{
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		} catch {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}

	get isPersonalizedOnboardingEnabled() {
		return this.currentUser.isSignupUser &&
		this.currentAccount.hasTempFeature('personalized_onboarding') &&
		this.currentAccount.subscription.account_in_trail &&
		!this.currentAccount.accountData.im_sandbox;
	}
}
