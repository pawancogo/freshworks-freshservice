import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { task } from 'ember-concurrency';
import { action } from '@ember/object';
import { API_URLS, NATIVE_APP, NATIVE_APP_FREE_CREDITS } from 'freshservice/constants/admin/document-templates/esign-settings';

export default class AdminDocumentTemplatesEsignSettingsCreditsComponent extends Component {
	@service currentAccount;
	@service currentUser;
	@service fetch;
	@service intl;
	@service flashMessages;

	@tracked esignMeteringInfo;
	@tracked showUsageInfoModal = false;

	freeCredits = NATIVE_APP_FREE_CREDITS;

	get hasSignatureCreditsAccess() {
		return this.currentAccount.hasFeature('esign_usage') && this.currentUser.hasAbilities(['manage_account']);
	}

	get subscriptionUrl() {
		return this.currentAccount.subscription.manage_subscription_url;
	}

	get isNativeEsignProviderSelected() {
		return this.args.savedEsignProvider.esign_app_id == NATIVE_APP.id;
	}

	get isSandbox(){
		return this.currentAccount.isSandbox || this.currentAccount.isImSandbox;
	}

	constructor() {
		super(...arguments);
		this.fetchEsignMeteringInfo.perform();
	}

	@(task(function * () {
		// Get the esign metering information to show the signature credits
		yield this.fetch.request(API_URLS.GET_ESIGN_METERING_INFO_URL, { method: 'GET' })
		.then(response => {
			let esignMeteringInfo = response && response.data || {};
			if(esignMeteringInfo.left_units < 0){
				esignMeteringInfo.left_units = 0;
			}
			this.esignMeteringInfo = esignMeteringInfo;
		})
		.catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	})) fetchEsignMeteringInfo;

	/**
	 * Toggle the accordion:
	 * Expand it, if native eSign is selected and it's currently collapsed.
	 * Collapse it, if non-native eSign is selected and it's currently expanded.
	*/
	@action
	onEsignProviderChange(elementRef) {
		const accordionTriggerButton = elementRef.querySelector('.ui-accordion-header-trigger');
		const isAccordionExpanded = accordionTriggerButton.getAttribute('aria-expanded') === 'true';
		const shouldToggle = (this.isNativeEsignProviderSelected !== isAccordionExpanded);
		if(shouldToggle) {
			accordionTriggerButton.click();
		}
	}
}
