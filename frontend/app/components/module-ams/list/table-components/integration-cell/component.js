import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';

/**
 * This component is used to display integration name field in table
 */
export default class ModuleAmsListTableLinkCellComponent extends Component {

	@service currentAccount;
	@service currentUser;

	get canConfigure() {
		return this.currentUser.hasAbility('configure_alert_management', this.args.row.workspaceId);
	}

	get wsPrefix() {
		return workspaceUrlPrefix(false);
	}

	get integrationURL() {
		return `/${this.wsPrefix}a/admin/itom/alert-integrations/${this.args.value}`;
	}
}
