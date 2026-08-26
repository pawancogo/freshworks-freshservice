import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminFreddyConfigsAdditionalConfigsSummaryGeneratorComponent extends Component {
	@service currentAccount;

	get isNotSlackTeamsInstalled(){
		return !this.currentAccount.installedApps.service_bot_slack && !this.currentAccount.installedApps.msteams;
	}

}
