import TableHeaderAdapter from 'freshservice/Class/adapters/table-header';

export default class PostIncidentReportHeaders extends TableHeaderAdapter {
	module = 'post-incident-report';

	urlForFindAll() {
		return super.urlForFindAll(this.module);
	}
}
