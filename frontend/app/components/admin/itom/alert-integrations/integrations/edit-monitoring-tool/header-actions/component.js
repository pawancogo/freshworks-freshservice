import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { EMBER_ROUTES } from 'freshservice/constants/ember-route';
export default class AdminItomAlertIntegrationEditMonitoringToolHeaderActions extends Component {

	alertsRoutes = EMBER_ROUTES.alerts;

	@service flashMessages;
	@service intl;
	@service currentUser;
	@service currentAccount;

	@tracked deleteModalActive = false;

	get hasViewAlertPrivilege() {
		return this.currentUser.hasAbility('view_alerts', this.currentAccount.currentWorkspaceId);
	}

	get showViewAlertsButton() {
		return this.hasViewAlertPrivilege && this.args.model.alerts;
	}

	onDeleteSuccess() {
		this.deleteModalActive = false;
		this.flashMessages.success(this.intl.t('fs.ams.admin.integration.delete_success'));
		this.args.onIntegrationDelete?.();
	}

	@action
	deleteIntegration() {
		this.args.model.destroyRecord()
			.then(() => {
				this.onDeleteSuccess();
			})
			.catch((e) => {
				if (e.errors?.[0].accepted) {
					this.onDeleteSuccess();
				} else {
					this.flashMessages.danger(this.intl.t('fs.ams.admin.integration.delete_failure'));
				}
			});
	}
}
