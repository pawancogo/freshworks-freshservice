import Route from '@ember/routing/route';

export default class PostIncidentReportsManageIndex extends Route {
	beforeModel() {
		this.replaceWith('admin.post-incident-reports.manage.templates');
	}
}
