import ApplicationAdapter from './application';

export default class ApplicationSyncStatusAdapter extends ApplicationAdapter {
	coalesceFindRequests = true;

	getUrl() {
		return `${this.host}/application-sync-statuses`;
	}

	urlForFindMany() {
		return this.getUrl();
	}

	urlForFindRecord(id) {
		return `${this.getUrl()}/${id}`;
	}
}
