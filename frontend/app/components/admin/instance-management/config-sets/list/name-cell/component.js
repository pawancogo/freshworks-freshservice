import Component from '@glimmer/component';

export default class InstanceManagementConfigSetsListNameCellComponent extends Component {
	constructor() {
		super(...arguments);
	}

	get isSyncStarted(){
		return this.args.row.status !== 'not_initiated';
	}

	get isMigratePage(){
		return this.args.options.config.isMigratePage;
	}

	get configSelectionPageRoute(){
		return this.isMigratePage ? 'admin.workspaces.migrate.config-sets.show' : 'admin.instance-management.config-sets.show';
	}

	get reviewPageRoute(){
		return this.isMigratePage ? 'admin.workspaces.migrate.config-sets.review' : 'admin.instance-management.config-sets.review';
	}

	get pageRoute(){
		return this.isSyncStarted ? this.reviewPageRoute : this.configSelectionPageRoute;
	}
}
