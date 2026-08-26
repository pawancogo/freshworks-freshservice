import AuthResponseHandlerAdapter from './auth-response-handler';
export default class EmailCommunicationAdapter extends AuthResponseHandlerAdapter {
    urlForCreateRecord(modelName, snapshot) {
		return `${this.host}/tickets/${snapshot.record.displayId}/communications`;
	}

	urlForFindRecord(id, modelName, snapshot) {
		return `${this.host}/tickets/${snapshot.adapterOptions.displayId}/communications/${id}?channel_type=${snapshot.adapterOptions.channelType}`;
	}

	urlForQuery(query) {
		let adapterOptions = query.adapter_options;
		delete query.adapter_options;
		return `${this.host}/tickets/${adapterOptions.displayId}/communications?channel_type=${adapterOptions.channelType}`;
	}

	handleResponse() {
			return super.handleResponse(...arguments, { isRedirectRequired: false });
	}
}