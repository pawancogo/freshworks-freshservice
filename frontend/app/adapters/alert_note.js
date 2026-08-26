import AmsAdminAdapter from './ams-admin-adapter';
import { inject as service } from '@ember/service';
export default class AlertNote extends AmsAdminAdapter {

	@service intl;

	ALERT_NOTE_ROUTE = '{host}/alerts/{alert_id}/notes'

	get host() {
    return super.hostWithoutWsPrefix;
	}

	urlForCreateRecord(modelName, snapshot) {
		let alertId = snapshot.adapterOptions["alert_id"];
		let notesUrl = this.intl.formatMessage(this.ALERT_NOTE_ROUTE, {host: this.host, alert_id: alertId});
		if (snapshot.adapterOptions["mode"] == 'create') {
			return notesUrl;
		} else {
			return notesUrl + '?resolve_alert=true';
		}
	}

	urlForUpdateRecord(id, modelName, snapshot) {
		let alertId = snapshot.adapterOptions["alert_id"];
		let notesUrl = this.intl.formatMessage(this.ALERT_NOTE_ROUTE, {host: this.host, alert_id: alertId});
		return notesUrl + `/${id}`;
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		let alertId = snapshot.adapterOptions["alert_id"];
		let notesUrl = this.intl.formatMessage(this.ALERT_NOTE_ROUTE, {host: this.host, alert_id: alertId});
		return notesUrl + `/${id}`;
	}

	urlForFindRecord(id, modelName, snapshot) {
		let alertId = snapshot.adapterOptions["alert_id"];
		let notesUrl = this.intl.formatMessage(this.ALERT_NOTE_ROUTE, {host: this.host, alert_id: alertId});
		return notesUrl;
	}

	urlForQuery(query /**, modelName */) {
		let alertId = query.alert_id;
		let notesUrl = this.intl.formatMessage(this.ALERT_NOTE_ROUTE, {host: this.host, alert_id: alertId});
		delete query.alert_id;
		return notesUrl;
	}
}
