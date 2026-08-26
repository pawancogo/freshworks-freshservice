import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { TEAMS_SETTINGS_URL, isTeamsVersionSupported } from 'freshservice/constants/triggers/form';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class ModuleTriggerFormChannelTeamsComponent extends Component {
	@service currentUser;
	@service currentAccount;
	
	showTeamVersionUpgradeBanner = !isTeamsVersionSupported(this.currentAccount);
	teamsSettingUrl = TEAMS_SETTINGS_URL;

	get isGlobalAdmin() {
		return this.currentUser.hasAbilities(['admin_tasks'], GLOBAL_WORKSPACE_DISPLAY_ID);
	}
}
