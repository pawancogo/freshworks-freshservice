import ApplicationAdapter from './application';

export default class SubscriberGroupAdapter extends ApplicationAdapter {
	urlForCreateRecord(_modelName, snapshot) {
		return this.getSubscriberGroupUrl(snapshot.adapterOptions.statusPageId);
	}

	urlForUpdateRecord(id, _modelName, snapshot) {
		return `${this.getSubscriberGroupUrl(snapshot.adapterOptions.statusPageId)}/${id}`;
	}

	urlForFindRecord(id, _modelName, snapshot) {
		return `${this.getSubscriberGroupUrl(snapshot.adapterOptions.statusPageId)}/${id}`;
	}

	urlForDeleteRecord(id, _modelName, snapshot) {
		return `${this.getSubscriberGroupUrl(snapshot.adapterOptions.statusPageId)}/${id}`;
	}

	getSubscriberGroupUrl(statusPageId) {
		return `${this.host}/status/pages/${statusPageId}/subscriber-groups`;
	}
}
