import ApplicationAdapter from './application';

import { SR_REQUESTED_ITEM_URL } from 'freshservice/constants/service-requests/common';

import { inject as service } from '@ember/service';

export default class RequestedItemAdapter extends ApplicationAdapter {
	@service intl;

	namespacePrefix = 'tickets';

	// TODO: Check if we navidate between tickets, namespace is updating properly for all tickets
	urlForQuery(query, path){
		this.namespace = `${this.namespacePrefix}/${query.ticket_id}`;
		delete query.ticket_id;
		return super.urlForQuery({}, path);
	}

	urlForDeleteRecord(id, modelName, snapshot) {
		let requestedItemsUrl = this.intl.formatMessage(SR_REQUESTED_ITEM_URL, {host: this.host, id: snapshot.adapterOptions['ticket_id']});
		return requestedItemsUrl + `/${id}`;
	}

	urlForCreateRecord(modelName, snapshot) {
		return this.intl.formatMessage(SR_REQUESTED_ITEM_URL, {host: this.host, id: snapshot.adapterOptions['ticket_id']});
	}
}
