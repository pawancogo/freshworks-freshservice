import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { URLS } from 'freshservice/constants/app-constants';
import { getUserFieldsConfig } from 'freshservice/utils/user-fields-config';

export default class UserFields extends Component {
	@service intl;
	@service currentAccount;

	@reads('args.user') user;
	@reads('args.reportingManager') reportingManager;

	get managerLink() {
		return this.intl.formatMessage(URLS.USER_PROFILE_URL, { user: this.user.reportingManagerId });
	}

	get fieldsConfig() {
		return getUserFieldsConfig({ user: this.user, reportingManager: this.reportingManager, intl: this.intl, isMSPEnabled: this.currentAccount.hasFeature('msp_plugin')});
	}
}
