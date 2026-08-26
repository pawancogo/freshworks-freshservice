import ApplicationAdapter from './application';

export default class StatusAttachmentAdapter extends ApplicationAdapter {
	
	getStatusAttachmentUrl(statusPageId) {
		return `${this.host}/status/pages/${statusPageId}/attachments`;
	}

	urlForCreateRecord(modelName, snapshot) {
		return `${this.getStatusAttachmentUrl(snapshot.adapterOptions.statusPageId)}`;
	}

}

