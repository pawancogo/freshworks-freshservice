import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';

export default class TaskTableHeaderAdapter extends TableHeaderAdapter {
	module = 'task'; 	// Generates: `/api/_/tasks/headers`

	urlForFindAll() {
		return super.urlForFindAll(this.module); 
	}

	urlForQuery() {
		return super.urlForQuery(this.module);
	}
}
