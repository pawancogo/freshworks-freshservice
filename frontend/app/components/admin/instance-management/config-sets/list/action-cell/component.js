import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class InstanceManagementConfigSetsListActionCellComponent extends Component {
	@service intl;
	@service currentUser;
	@service flashMessages;

	@tracked showConfigSetModal = false;
	@tracked showDeleteConfigSetModal = false;

	constructor() {
		super(...arguments);
	}

	get hasTargetAccount(){
		return this.args.row.targetAccountId;
	}

	get showActions(){
		return this.args.row.status === 'not_initiated' && this.hasTargetAccount && this.currentUser.isAdmin;
	}

	get isMigratePage(){
		return this.args.options.config.isMigratePage;
	}

	@action
	openConfigSetModal(){
		this.showConfigSetModal = true;
	}

	@action
	closeConfigSetModal(){
		this.showConfigSetModal = false;
	}

	@action
	openDeleteConfigSetModal(){
		this.showDeleteConfigSetModal = true;
	}

	@action
	deleteConfigSet() {
		this.args.row.destroyRecord().then(() => {
			this.showDeleteConfigSetModal = false;
			this.flashMessages.success(this.intl.t('fs.instance_management.config_set.delete.success_msg'));
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}
}
