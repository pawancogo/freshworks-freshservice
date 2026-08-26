import Route from "@ember/routing/route";
import { inject as service } from "@ember/service";
import { openUrl } from "freshservice/utils/common";

import { handleNonWorkspaceRouteChange, isInvalidWsPath } from 'freshservice/utils/workspace';
import { WORKSPACE_SPECIFIC_MODULES } from 'freshservice/utils/workspace';

export default class ItomRoute extends Route {
	@service flashMessages;
	@service currentAccount;
	@service("alerts") alertsService;
	@service intl;
	@service router;

	setupController(controller, model, transition) {
		super.setupController(controller, model, transition);
		const targetName = transition?.targetName.split('.')[2];
		if(WORKSPACE_SPECIFIC_MODULES.indexOf(targetName) !== -1) {
			handleNonWorkspaceRouteChange(this.router);
		}
	}

	beforeModel(transition) {
		let target = transition.targetName;
		let targetName = target.split('.')[2];
		if(WORKSPACE_SPECIFIC_MODULES.indexOf(targetName) !== -1 && isInvalidWsPath(this.currentAccount)) {
			this.flashMessages.danger(this.intl.t('fs.errors.not_allowed'));
			transition.abort();
			this.transitionTo('dashboard.index');
			return;
		}
		if(
				(['alert-integrations', 'alert-rules', 'alert-grouping'].indexOf(targetName) !== -1 && !this.alertsService.canAccessAdminAlerts) ||
				(targetName === 'oncall-schedules' &&  !this.currentAccount.hasFeature("oncall_scheduling"))
			){
			transition.abort();
			this.flashMessages.danger(this.intl.t("fs.errors.generic_error"));
			openUrl("dashboard");
		}
	}
}
