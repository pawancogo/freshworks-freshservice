import Component from '@glimmer/component';
import { action } from '@ember/object';
import { isArray } from '@ember/array';
import { inject as service } from '@ember/service';
import { getDataFromAlert } from 'freshservice/utils/modules/ams/alert';

export default class ModuleTicketsDetailsTabsAlertsAssociateIncidentComponent extends Component {
	@service intl;
	@service flashMessages;
	@service('alerts') alertsService;
	@service currentAccount;

	get title() {
		const incidentType = getDataFromAlert(this.args.selectedAlerts, 'incidentType');
		return this.currentAccount.hasTempFeature('itom_dis_alert_inc') ? `fs.tickets.alerts.move_to_${incidentType}` : `fs.ams.bulk_actions.associate_${incidentType}`;
	}

	@action
	associateIncidentCallback(data) {
		if (data.values && isArray(this.args.selectedAlerts) && this.args.selectedAlerts.length > 0) {
			let incidentId = ['new_incident', 'new_major_incident'].includes(data.operation) ? data.values.displayId : data.values.displayId[0];
			this.alertsService.doBulkAssociateIncident.perform(this.args.selectedAlerts, incidentId, data.values.refId)
				.then((response) => {
					if (response.failed.length === 0) {
						this.flashMessages.success(this.intl.t('fs.tickets.alerts.moved_alert_success'));
					} else {
						this.flashMessages.danger(this.intl.t('fs.tickets.alerts.moved_alert_failure', { alert_count: response.failed.length }) );
					}
					this.args.associateIncidentCB(response.success);
				})
				.catch(() => {
					this.flashMessages.danger(this.intl.t("fs.errors.something_went_wrong"));
				});
		}
	}
}
