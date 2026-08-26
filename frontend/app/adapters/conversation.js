import ApplicationAdapter from './application';

export default class ConversationAdapter extends ApplicationAdapter {
	urlForQuery (query) {
		let ticketId = query.ticket;
		delete query.ticket;
		return `${this.host}/tickets/${ticketId}/conversations`;
	}
}
