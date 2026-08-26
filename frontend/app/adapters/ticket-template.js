import ApplicationAdapter from './application';

export default class TicketTemplateAdapter extends ApplicationAdapter {
    urlForFindAll() {
		return `${this.host}/ticket-templates`;
	}

    urlForFindRecord(id) {
		return `${this.host}/ticket-templates/${id}`;
	}

	urlForQuery() {
		return `${this.host}/ticket-templates`;
	}
}
