import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';
import { FREDDY_CONFIGS } from 'freshservice/constants/admin/freddy-configs';
import { shouldShowStsConsentBanner } from 'freshservice/utils/freddy-configs/sts-consent-checks';

export default class AdminFreddyConfigsContentComponent extends Component {
	@service intl;
	@service currentAccount;
	@service('freddy-configs-data') freddyConfigsData;
	showStsConsentDesc = shouldShowStsConsentBanner(this.currentAccount);

	get freddyConfigs() {
		return FREDDY_CONFIGS(this.intl, this.currentAccount, this.freddyConfigsData.apiData);
	}

	get configDescription() {
		if (shouldShowStsConsentBanner(this.currentAccount)) {
			return htmlSafe(this.intl.t('freddy_configs.configs_description_with_sts'));
		}
		return htmlSafe(this.intl.t('freddy_configs.configs_description'));
	}
}
