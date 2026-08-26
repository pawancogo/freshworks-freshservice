import Component from "@glimmer/component";
import { inject as service } from "@ember/service";
import { action, computed } from "@ember/object";
import { isEmpty } from "@ember/utils";
import { throttle } from "@ember/runloop";
import { addListener } from "@ember/object/events";

export default class ModuleAmsListAutoRefreshComponent extends Component {
	@service intl;
	@service router;
	@service("sockets.alert-auto-refresh-rts") alertAutoRefresh;

	@computed("alertAutoRefresh.{createdAlerts.length,updatedAlerts.length}")
	get showAutoRefreshNotification() {
		return !isEmpty(this.alertAutoRefresh.createdAlerts)
			|| !isEmpty(this.alertAutoRefresh.updatedAlerts);
	}

	@computed("alertAutoRefresh.{createdAlerts.length,updatedAlerts.length}")
	get notifications() {
		let notifications = [
			{ count: this.alertAutoRefresh.createdAlerts.length, label: this.createdAlertLabel },
			{ count: this.alertAutoRefresh.updatedAlerts.length, label: this.updatedAlertLabel },
		];
		return notifications;
	}

	get createdAlertLabel() {
		let key = this.cardinality(this.alertAutoRefresh.createdAlerts.length);
		return this.intl.t(`fs.ams.list.auto_refresh.created.${key}`);
	}

	get updatedAlertLabel() {
		let key = this.cardinality(this.alertAutoRefresh.updatedAlerts.length);

		return this.intl.t(`fs.ams.list.auto_refresh.updated.${key}`);
	}

	cardinality(count) {
		return count > 1 ? "plural" : "singular";
	}

	onAlertsUpdatedChange(){
		if(this.alertAutoRefresh.updatedAlerts.length > 0){	
			throttle(this, this.args.onAlertsUpdated, this.alertAutoRefresh.updatedAlerts, 1000, false);
		}
	}

	constructor() {
		super(...arguments);
		this.alertAutoRefresh.initializeRTSConnection();
		this.router.on('routeWillChange', this, function(/* transition */){
			this.alertAutoRefresh.resetAlerts();
		});
		//TODO: change the event name to ` alerts::updated `
		addListener(this.alertAutoRefresh, "updatedAlerts", () => {
			this.onAlertsUpdatedChange();
		});
	}

	@action
	refreshAlertList() {
		this.args.onAutoRefreshReload();
		this.alertAutoRefresh.resetAlerts();
	}

	willDestroy() {
		super.willDestroy(...arguments);
		this.alertAutoRefresh.closeRTSConnection(true);
	}
}
