import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';

export default class TicketTableHeaderAdapter extends TableHeaderAdapter {
	module = 'ticket'; 		// Generates: `/api/_/tickets/headers`

	urlForFindAll() {
		return super.urlForFindAll(this.module);
	}

	urlForQuery() {
		return super.urlForQuery(this.module);
	}
}
