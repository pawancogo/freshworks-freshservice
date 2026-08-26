import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';

export default class WorkspaceTableHeaderAdapter extends TableHeaderAdapter {
	module = 'workspace_view'; // Generates: `/api/_/workspace_view/headers`

	urlForFindAll() {
		return super.urlForFindAll(this.module);
	}

	urlForQuery() {
		return super.urlForQuery(this.module);
	}
}
