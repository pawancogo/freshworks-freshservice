import ApplicationAdapter from "./application";
import { loc } from '@ember/string';
import { URLS } from 'freshservice/constants/ticket';

export default class TicketFreshdeskAdapter extends ApplicationAdapter {
	urlForFindRecord(id /** , modelName, snapshot */ ) {
		return `${this.host}/${loc(URLS.FRESHDESK_TICKET, [id])}`;
	}
}
