import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

const APP_KEYS = {
	slack : 'slack',
	ms_teams : 'msteams'
};

export default class AppCardComponent extends Component {
	@service currentAccount;

	get isUninstallInProgress() {
		let appKey = APP_KEYS[this.args.app.key];
		return appKey && this.currentAccount.accountData[`${appKey}_uninstall_in_progress`];
	}
}
