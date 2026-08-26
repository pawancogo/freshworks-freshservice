import StatusPageAppAdapter from './status-page-app';

export default class SubscriberAdapter extends StatusPageAppAdapter {

	urlForQuery(query) {
		const pageId = query.adapterOptions?.statusPageId;
		if (!pageId) {
			return super.urlForQuery(...arguments);
		}

		const searchParams = new URLSearchParams();
		Object.keys(query.queryParams).forEach((key) => {
			const value = query.queryParams[key];
			if (value !== undefined) {
				searchParams.set(key, `${value}`);
			}
		});
		delete query.adapterOptions;
		delete query.queryParams;
		const filterQuery = searchParams.toString();
		return `${this.getSubscriberUrl(pageId)}${filterQuery ? `?${filterQuery}` : ''}`;
	}

	urlForCreateRecord(_modelName, snapshot) {
		return this.getSubscriberUrl(snapshot.adapterOptions.statusPageId);
	}

	urlForFindRecord(id, _modelName, snapshot) {
		return `${this.getSubscriberUrl(snapshot.adapterOptions.statusPageId)}/${id}`;
	}

	urlForUpdateRecord(id, _modelName, snapshot) {
		return `${this.getSubscriberUrl(snapshot.adapterOptions.statusPageId)}/${id}`;
	}

	urlForDeleteRecord(id, _modelName, snapshot) {
		return `${this.getSubscriberUrl(snapshot.adapterOptions.statusPageId)}/${id}`;
	}

	getSubscriberUrl(statusPageId) {
		return `${this.host}/status/pages/${statusPageId}/subscribers`;
	}
}
