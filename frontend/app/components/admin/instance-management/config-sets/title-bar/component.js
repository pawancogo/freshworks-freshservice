import Component from '@glimmer/component';
import { inject as service } from '@ember/service';

export default class InstanceManagementConfigSetsTitleBarComponent extends Component {
	@service currentAccount;
	@service workspaces;

	get sourceName(){
		return this.args.isMigratePage ? this.workspaces.primaryWorkspace.name : this.currentAccount.accountName; 
	}

	get showStatusLabel(){
		return this.args.isReviewPage && this.args.model.status !== 'not_initiated';
	}
}
