import ApplicationAdapter from './application';

export default class AttachmentAdapter extends ApplicationAdapter {
	urlForQuery(query) {
		if(query.ticketId) {
			let ticketId = query.ticketId;
			delete query.ticketId;
			return `${this.host}/tickets/${ticketId}/linked-attachments`;
		}
		return super.urlForQuery(...arguments);
	}
}
