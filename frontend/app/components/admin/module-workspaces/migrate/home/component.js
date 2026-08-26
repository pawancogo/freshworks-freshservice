import Component from '@glimmer/component';
import { run } from '@ember/runloop';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { getEnvValue } from 'freshservice/utils/common';

export default class AdminModuleWorkspacesMigrateHomeComponent extends Component {
	@service flashMessages;
	@service currentUser;
	@service currentAccount;
	@service fetch;
	@service intl;
	@service workspaces;

	refreshCounter = 0;
	isFlagEnabled = this.currentAccount.hasTempFeature('ws_configs_migration');
	@tracked showLoader = !this.isFlagEnabled;

	constructor() {
		super(...arguments);
		if(!this.isFlagEnabled){
			this.checkDataStatus();
		}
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
				testId: "organize-workspaces"
			}
		];
	}

	get isDisabled(){
		return !(this.currentUser.isPlayGod || this.currentUser.hasAbility('manage_workspace', this.workspaces.primaryWorkspace.id))
	}

	@action
	checkDataStatus(){
		this.fetch.request('workspaces/organize-workspace').then((res) =>{
			if(res.organize_workspace_status === 'completed'){
				this.showLoader = false;
			}
		else if(res.organize_workspace_status !== 'completed' && this.refreshCounter !== 5){
			run.later(() => {
				this.checkDataStatus();
			}, getEnvValue({ prod: 10000, test: 100 }));
			this.refreshCounter++;
		}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}
}
