import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class AdminModuleWorkspacesMigrateConfigsComponent extends Component {
    @service intl;

	disableConfigBtn = false;
	clonedInstances = [];

	constructor() {
		super(...arguments);
	}

    get breadcrumbs() {
		return [
			{
			  title: this.intl.t("fs.workspaces.manage_workspaces"),
			  testId: "go-to-workspaces",
			  linkToPjax: {
				transitionTo: {
				  name: "admin.workspaces.index"
				}
			  }
			},
			{
				title: this.intl.t("fs.workspaces.migrate.organize_workspaces"),
				testId: "organize-workspaces",
				linkToPjax: {
					transitionTo: {
						name:"admin.workspaces.migrate.index"
					}
				}
			},
			{
				title: this.intl.t("fs.workspaces.migrate.clone_configs"),
				testId: "clone-configs"
			}
		];
	}

}
