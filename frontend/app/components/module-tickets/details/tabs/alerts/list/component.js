import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { A } from '@ember/array';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';

export default class ModuleTicketsDetailsTabsAlertsListComponent extends Component {
	@service currentAccount;
	@service('alerts') alertsService;

	@tracked associatedAlertsList = A([]);
	@reads('args.alertsList', A([])) alertsList;
	@reads('args.selectedAlerts', A([])) selectedAlerts;

	get isDetachAlertFeatureEnabled() {
		return this.currentAccount.hasTempFeature('itom_dis_alert_inc');
	}

	get selectedAlertIds() {
		return this.selectedAlerts.mapBy('id');
	}

	get enableAlertSelection() {
		return this.args.canManageAlerts();
	}

	@action
	onSelectAll(event) {
		if (event.target.checked) {
			this.args.onSelectAlerts(A(this.args.alertsList));
		} else {
			this.args.onSelectAlerts(A([]));
		}
	}

	@action
	onChange(alert, event) {
		if (event.target.checked) {
			if (!this.selectedAlertIds.includes(alert.id)) {
				const selectedAlerts = A(this.selectedAlerts);
				selectedAlerts.pushObject(alert);
				this.args.onSelectAlerts(selectedAlerts);
			}
		} else {
			const selectedAlerts = A(this.selectedAlerts.rejectBy('id', alert.id));
			this.args.onSelectAlerts(selectedAlerts);
		}
	}
}
