import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { htmlSafe } from '@ember/template';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { run } from '@ember/runloop';
import { tracked } from '@glimmer/tracking';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { MODULE_ICON } from 'freshservice/constants/admin/instance-management/module-icons';

export default class InstanceManagementConfigSetsSummaryComponent extends Component {
	@service flashMessages;
	@service router;
	@service fetch;
	@service intl;

	@tracked configTypes = [];
	@tracked configMetaCount = [];
	@tracked selectedModule = {
		module_type: '',
		module_label: this.intl.t('fs.instance_management.configurations.all_changes')
	};
	@tracked calculatingActions = true;
	@tracked allowEdit = true;
	@tracked totalCount = 0;

	wsPrefix = workspaceUrlPrefix(true);

	get isMigratePage(){
		return this.args.isMigratePage;
	}
	
	get breadcrumbs() {
		if (this.isMigratePage) {
			return  [
				{
				  title: this.intl.t("fs.workspaces.manage_workspaces"),
				  testId: "go-to-workspaces",
				  linkToPjax: {
					transitionTo: {
					  name: "admin.workspaces.index",
					},
				  }
				},
				{
					title: this.intl.t("fs.workspaces.migrate.organize_workspaces"),
					testId: "organize-workspaces",
					linkToPjax: {
					  transitionTo: {
						name: "admin.workspaces.migrate.index",
					  },
					}
				},
				{
					title: this.intl.t("fs.workspaces.migrate.clone_configs"),
					testId: "clone-configs",
					linkToPjax: {
					  transitionTo: {
						name: "admin.workspaces.migrate.config-sets.index",
					  },
					}
				},
				{
					title: this.args.model.name,
					testId: "migrate-config-set-name"
				}
			];
		} else {
			return [
				{
					title: this.intl.t('fs.instance_management.title'),
					testId: 'instance-management-title',
					linkToPjax: {
					  transitionTo: {
						name: "admin.instance-management.config-sets",
					  },
					},
				},
				{
					title: this.args.model.name,
					testId: "inst-management-config",
				}
			]
		}
	}

	constructor() {
		super(...arguments);

		if(this.args.model.status === 'not_initiated'){
			this.checkActionStatus();
		}
		else{
			this.allowEdit = false;
			this.calculatingActions = false;
			this.fetchConfigsMeta.perform();
		}
	}

	moduleIcon(name){
		return MODULE_ICON(name);
	}

	@(task(function* () {
		yield this.fetch.request(`${this.wsPrefix}/instance-management/config-sets/${this.args.model.id}/config-items-meta`).then(data =>{
			const total_count = data.config_set.reduce((accumulator, obj) => {
				return accumulator + obj.count;
			}, 0);
			this.configTypes = [{
				module_type: '',
				module_label: this.intl.t('fs.instance_management.configurations.all_changes'),
				count: total_count
			}].concat(data.config_set);

			this.configTypes.forEach(item => {
				this.configMetaCount[item.module_type] = item.count;	
			});
			this.totalCount = total_count;
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable()) fetchConfigsMeta;

	@action
	setCurrentModule(obj){
		this.selectedModule = obj;
	}

	@action
	syncConfigs(){
		this.fetch.request(`${this.wsPrefix}/instance-management/config-sets/${this.args.model.id}/selective-sync`, {
			method: 'POST',
			body: {}
		}).then(() => {
			if(this.args.isMigratePage){
				this.flashMessages.success(htmlSafe(this.intl.t('fs.workspaces.migrate.config_set.sync_started_msg', {name: this.args.model.name, target: this.args.model.targetWorkspace.name})));
				this.router.transitionTo('admin.workspaces.migrate.config-sets.index');
			}
			else{
				this.flashMessages.success(htmlSafe(this.intl.t('fs.instance_management.configurations.sync_started_msg', {name: this.args.model.name, target: this.args.model.targetAccountName})));
				if(!localStorage.getItem('sandbox-feedback-widget-open') && !localStorage.getItem('sandbox-feedback-widget-shown')){
					localStorage.setItem('sandbox-feedback-widget-open', true); // to open feedback when sync started first time
				}
				this.router.transitionTo('admin.instance-management.config-sets');
			}
		}).catch((e) => {
			if(e.errors && e.errors[0] && e.errors[0].message){
				this.flashMessages.danger(e.errors[0].message, { timeout: 10 * 1000 });
			}
			else{
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		});
	}

	@action
	checkActionStatus(){
		this.fetch.request(`${this.wsPrefix}/instance-management/config-sets/${this.args.model.id}/calculate-action-status-response`).then((res) =>{
			if(res.message === 'action_status_completed'){
				this.calculatingActions = false;
				this.fetchConfigsMeta.perform();
			}
			else if(res.resp_code === 'calculating'){
				run.later(() => {
					this.checkActionStatus();
				}, 3000);
			}
			else if(res.message === 'action_status_failed'){
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}
}
