import AmsAdminAdapter from './ams-admin-adapter';

export default class AlertLogAdapter extends AmsAdminAdapter {
	get host() {
		return super.hostWithoutWsPrefix;
	}

	urlForQuery(query /**, modelName */) {
		let alert_id = query.alert_id;
		delete query.alert_id;
		return `${this.host}/alerts/${alert_id}/logs`;
	}
}
