import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';

export default class ProblemTableHeaderAdapter extends TableHeaderAdapter {
	module = 'problem'; 	// Generates: `/api/_/problems/headers`

	urlForFindAll() {
		return super.urlForFindAll(this.module);
	}

	urlForQuery() {
		return super.urlForQuery(this.module);
	}
}
