import ApplicationAdapter from "./application";
import { loc } from '@ember/string';
import { URLS } from 'freshservice/constants/ticket';

export default class TicketFreshdeskConversationAdapter extends ApplicationAdapter {
	urlForQuery(query /** , modelName, snapshot */ ) {
		const id = query.id;
		delete query.id;
		return `${this.host}/${loc(URLS.FRESHDESK_TICKET_CONVERSATION, [id])}`;
	}
}
