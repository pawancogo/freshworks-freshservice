
import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';

export default class ReleaseTableHeaderAdapter extends TableHeaderAdapter {
	module = 'release'; 	// Generates: `/api/_/releases/headers`

	urlForFindAll() {
		return super.urlForFindAll(this.module);
	}

	urlForQuery() {
		return super.urlForQuery(this.module);
	}
}
