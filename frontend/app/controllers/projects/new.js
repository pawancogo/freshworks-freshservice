import Controller from '@ember/controller';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ProjectsNewController extends Controller {
	@service intl;
	queryParams = [{
		templateId: 'template_id'
	}];

	@tracked templateId = null;

	get breadcrumbs() {
		return [
			{
				title: this.intl.t("fs.projects.title"),
				testId: "projects-title",
				href: "/a/project_management/projects"
			},
			{
				title: this.intl.t("fs.common.breadcrumbs.project"),
				testId: "project-breadcrumb"
			}
		];
	}
}
