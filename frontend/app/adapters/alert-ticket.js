import ApplicationAdapter from './application';
import { ITILDESK_AMS_NAMESPACE } from 'freshservice/constants/ams/common';

export default class AlertTicket extends ApplicationAdapter {

	// Builds URL for a record.save() call when the record was
	// created locally using store.createRecord().

	//TODO: scope to /alert_management in BE and FE

  urlForCreateRecord() {
		return `${this.host}/${ITILDESK_AMS_NAMESPACE}/tickets`;
	}

	urlForFindRecord(id /** , modelName, snapshot */ ) {
		return `${this.host}/tickets/${id}`;
	}
}
