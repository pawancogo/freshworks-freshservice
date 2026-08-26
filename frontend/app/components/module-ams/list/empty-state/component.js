import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { SUPPORT_ARTICLE_LINKS } from 'freshservice/constants/ams/common';

export default class ModuleAmsListEmptyStateComponent extends Component {

	@service currentUser;
	@service currentAccount;

	supportArticleLink = SUPPORT_ARTICLE_LINKS.INTEGRATION;

	get isAMSEnabled() {
		return this.currentAccount.hasWorkspaceFeature('alert_management');
	}

	get canManageAlerts() {
		return this.currentUser.hasAbility('configure_alert_management', this.currentAccount.currentWorkspaceId);
	}

	get isAllView() {
		return this.args.currentView === 'all_alerts';
	}

}
