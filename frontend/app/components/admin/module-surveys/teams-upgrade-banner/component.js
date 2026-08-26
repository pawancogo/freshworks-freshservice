import Component from '@glimmer/component';
import { htmlSafe } from '@ember/template';
import { inject as service } from '@ember/service';
import { TEAMS_SETTINGS_URL, isTeamsVersionSupported } from 'freshservice/constants/triggers/form';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class ModuleSurveysTeamsUpgradeBanner extends Component {
	@service currentUser;
	@service currentAccount;
	@service intl;

	showTeamVersionUpgradeBanner = !isTeamsVersionSupported(this.currentAccount);
	teamsSettingUrl = TEAMS_SETTINGS_URL;

	get isGlobalAdmin() {
		return this.currentUser.hasAbilities(['admin_tasks'], GLOBAL_WORKSPACE_DISPLAY_ID);
	}

	get upgradeTeamsMessage() {
		return this.isGlobalAdmin ?
			htmlSafe(this.intl.t('fs.surveys.team_upgrade_admin_msg', { upgrade_url: this.teamsSettingUrl }))
			: this.intl.t('fs.surveys.team_upgrade_non_admin_msg');
	}
	
}