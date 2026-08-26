
import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';

export default class ChangeTableHeaderAdapter extends TableHeaderAdapter {
	module = 'change'; 	// Generates: `/api/_/changes/headers`

	urlForFindAll() {
		return super.urlForFindAll(this.module);
	}

	urlForQuery() {
		return super.urlForQuery(this.module);
	}
}
