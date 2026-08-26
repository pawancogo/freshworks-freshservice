import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { isTeamsVersionSupported } from 'freshservice/constants/triggers/form';
import { SERVICEBOT_MS_TEAMS_PATH, APP_LIST } from 'freshservice/constants/collaboration';

export default class ServicebotSurveyComponent extends Component {
	@service intl;
	@service currentAccount;
	isTeamsApp = this.args.appName === this.intl.t('fs.common.ms_teams');

	get showUpgradeBtn() {
		return this.isTeamsApp && !isTeamsVersionSupported(this.currentAccount);
	}

	get isMsTeamsUnifiedEntry() {
		return this.isTeamsApp && this.currentAccount.hasTempFeature('msteams_unified_entry');
	}

	get teamsUpgradeUrl() {
		return this.isMsTeamsUnifiedEntry ? SERVICEBOT_MS_TEAMS_PATH : APP_LIST?.find(app => app.key === 'ms_teams')?.upgrade?.links?.authorize;
	}
}
