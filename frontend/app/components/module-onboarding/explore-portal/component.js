import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import window from 'ember-window-mock';
export default class ModuleOnboardingExplorePortalComponent extends Component {
	@service intl;
	@service fetch;
	@service flashMessages;
	@service currentAccount;
	@service currentUser;

	signUpUserNotVerified = this.currentUser.signUpUserNotVerified;
	userEmail = this.currentUser.userEmail;
	httpsText = 'https://';
	domain = '.freshservice.com';
	domainUrl = `${this.httpsText}${this.currentAccount.full_domain}`;
	portalId = this.currentAccount.portalId
	@tracked copyTooltip = this.intl.t('fs.common.copy');
	@tracked activationEmailSent = false;
	@tracked accountDomain = this.currentAccount.full_domain.split('.')[0];

	get editPortalUrl() {
		return `/itil/portals/${this.portalId}/edit`
	}

	@(task(function* () {
		try {
			let formData = {
				old_url: this.currentAccount.full_domain,
				new_url: this.accountDomain,
			};

			let response = yield this.fetch.request(
				'getting-started/account/change-helpdesk-url',
				{
					method: 'PATCH',
					body: formData,
				}
			);
			let data = yield response;
			if (data.status) {
				window.open(`https://${data.url}/support/home`, '_self');
			} else {
				this.flashMessages.danger(data.msg);
			}
		} catch (error) {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		}
	}).drop())
	updateHelpdeskUrl;

	@action
	toggleModal() {
		this.args.toggleModal();
	}
	@action
	updateAccountDomain(event) {
		this.accountDomain = event.target.value;
	}
	@action
	changeAccountDomain() {
		this.updateHelpdeskUrl.perform();
	}
	@action
	onSuccessCopyLink() {
		this.copyTooltip = this.intl.t('fs.common.copied');
	}
	@action
	resendEmail() {
		const activationLinkEl = document.querySelector('.profile-email-verification .activation-link:not(.sent)');
		if (activationLinkEl) {
			activationLinkEl.click();
			this.activationEmailSent = true;
		}
	}
}
