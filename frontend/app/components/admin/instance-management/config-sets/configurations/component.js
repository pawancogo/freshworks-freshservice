import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { A } from '@ember/array';
import { run } from '@ember/runloop';
import { workspaceUrlPrefix } from 'freshservice/utils/workspace';
import { GLOBAL_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';
import { FLAG_BASED_CONFIGS } from 'freshservice/constants/admin/instance-management/module-icons';

export default class InstanceManagementConfigSetsConfigurationsComponent extends Component {
	@service currentAccount;
	@service flashMessages;
	@service router;
	@service fetch;
	@service intl;

	@tracked configTypes = [];
	@tracked configTypesRawData = [];
	@tracked selectedModule = null;
	@tracked selectedGroup = null;

	@tracked showConfigSetModal = false;
	@tracked showDeleteConfigSetModal = false;
	@tracked showDependencyModal = false;

	@tracked hasSelectedRows = false;
	@tracked configSelection = {
		added: A([]),
		removed: A([]),
		removedIds: A([])
	}
	@tracked currentTableData = [];
	@tracked totalConfigsCount = 0;
	@tracked dependencyItems = [];
	@tracked dependencyMeta = {};
	@tracked showDependencyLoader = false;

	wsPrefix = workspaceUrlPrefix(true);
	@tracked configMetaCount;
	selectionLimit = 250;

	constructor() {
		super(...arguments);
		this.configMetaCount = {};
		this.fetchConfigsMeta.perform();
	}

	get model(){
		return this.args.model;
	}

	get syncInitiated(){
		return this.model.status !== 'not_initiated';
	}

	get disableSaveBtn(){
		return this.totalConfigsCount === 0 || this.selectionExceeded || this.syncInitiated;
	}

	get selectionExceeded(){
		return this.totalConfigsCount > this.selectionLimit;
	}

	get configSetURL(){
		return `${this.wsPrefix}/instance-management/config-sets/${this.model.id}`;
	}

	get isMigratePage(){
		return this.args.isMigratePage;
	}

	get firstSelectedModule(){
		if(this.currentAccount.isSingleWsMode)
			return this.configTypes.find(obj => obj.visible);
		if(!this.isMigratePage && this.currentAccount.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) // global ws
			return this.configTypes.find(obj => obj.global && obj.visible);
		return this.configTypes.find(obj => obj.local && obj.visible);	// local ws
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
					testId: "organize-workspace",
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
					title: this.model.name,
					testId: "config-set-name"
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
					title: this.model.name,
					testId: "config-set-name"
				}
			]
		}
	}

	@(task(function* () {
		const params = this.isMigratePage ? `?ws_migrate_page=true&config_set_id=${this.model.id}` : '';
		yield this.fetch.request(`${this.wsPrefix}/instance-management/instance-configurations/configuration-types${params}`).then(data =>{
			// If the user is in a global workspace, check if the account has or is old sandbox and remove business object configuration from the Global WS config sets if it is not enabled
			if (this.currentAccount.currentWorkspaceId === GLOBAL_WORKSPACE_DISPLAY_ID) {
				let businessObjIdx = data.instance_configurations.findIndex(config => config.module_type === FLAG_BASED_CONFIGS.customObjects);
				if (this.currentAccount.hasOrIsOldSandboxAccount) {
					data.instance_configurations?.splice(businessObjIdx, 1);
				}
			}
			this.configTypesRawData = data.instance_configurations;
			this.configTypes = data.instance_configurations;
			this.selectedModule = this.firstSelectedModule;
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable()) fetchModuleTypes;

	@(task(function* () {
		yield this.fetch.request(`${this.configSetURL}/config-items-meta`).then(data =>{
			let totalCount = 0;
			const newConfigMetaCount = {};
			data.config_set.forEach(item => {
				newConfigMetaCount[item.module_type] = item.count;
				totalCount += item.count;
			});
			this.configMetaCount = newConfigMetaCount;
			this.hasSelectedRows = totalCount;
			this.totalConfigsCount = totalCount;
			this.fetchModuleTypes.perform();
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable()) fetchConfigsMeta;

	@action
	setCurrentModule(obj, event){
		this.selectedModule = obj;
		if(event.target?.closest('.has-group')){
			this.selectedGroup = obj.module_group;
		}
	}

	@action
	onConfigSelection(selectedRows){
		this.hasSelectedRows = selectedRows.length;

		let isSelectAll = selectedRows.length === this.currentTableData.length,
			isRemoveAll = selectedRows.length === 0;

		if(isSelectAll){
			selectedRows.forEach(row => this.rowClickCallback(row, {target: {checked: true}}, true));
			this.setSelectedRowIds(selectedRows.map(row => row.id));
			this.configTypes = this.configTypesRawData;
		}
		else if(isRemoveAll){
			this.setSelectedRowIds(selectedRows.map(row => row.id), true);
			this.currentTableData.forEach(row => this.rowClickCallback(row, {target: {checked: false}}, true));
			this.configTypes = this.configTypesRawData;
		}
		this.totalConfigsCount = Object.values(this.configMetaCount).reduce((partialSum, val) => partialSum + val, 0);
	}

	@action
	rowClickCallback(config, event, isBulkSelect){
		if(this.configMetaCount[config.moduleType] === undefined){
			this.configMetaCount = { ...this.configMetaCount, [config.moduleType]: 0 };
		}
		const currentConfigCount = this.configMetaCount[config.moduleType];
		// select row
		if(event.target.checked === true){
			if(!this.configSelection.added.includes(config.id)){
				this.configMetaCount = { 
					...this.configMetaCount, 
					[config.moduleType]: currentConfigCount + 1 
				};
				this.configSelection.added.pushObject(config.id);
			}
			if(config.configSetItemId){ // uncheck and check saved row case
				this.configSelection.removed.removeObject(config.configSetItemId);
			}
			this.configSelection.removedIds.removeObject(config.id);
		}
		else if(event.target.checked === false){
			if(!this.configSelection.removedIds.includes(config.id)){
				this.configSelection.removedIds.pushObject(config.id);
				const newConfigCount = currentConfigCount > 0 ? currentConfigCount - 1 : 0;
				if(config.configSetItemId){ // remove saved row
					this.configSelection.removed.pushObject(config.configSetItemId);
					this.configMetaCount = { ...this.configMetaCount, [config.moduleType]: newConfigCount };
				}
				else if(this.configSelection.added.includes(config.id)){ // removing unsaved added record
					this.configMetaCount = { ...this.configMetaCount, [config.moduleType]: newConfigCount };
				}
			}
			this.configSelection.added.removeObject(config.id);
		}
		if(!isBulkSelect && (event.target.checked === true || event.target.checked === false)){
			this.configTypes = this.configTypesRawData;
		}
	}

	@action
	onTableDataFetched(rows){
		let selectedRowIds = [];
		selectedRowIds = rows.filter(row => (row.selected || this.configSelection.added.includes(row.id))).map(row => row.id);
		this.setSelectedRowIds(selectedRowIds);
		this.currentTableData = rows;
		this.hasSelectedRows = selectedRowIds.length; // current table selection
	}

	@action
	setSelectedRowIds(ids, isRemove){
		ids.forEach(id => {
			if(!this.configSelection.added.includes(id) && !this.configSelection.removedIds.includes(id)){
				this.configSelection.added.pushObject(id);
			}
			else if(isRemove){
				this.configSelection.added.removeObject(id);
			}
		});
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
		this.model.destroyRecord().then(() => {
			this.showDeleteConfigSetModal = false;
			this.flashMessages.success(this.intl.t('fs.instance_management.config_set.delete.success_msg'));
			if(this.args.isMigratePage)
				this.router.transitionTo('admin.workspaces.migrate.config-sets.index');
			else
				this.router.transitionTo('admin.instance-management.config-sets');
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	@action
	addConfigs(){
		if(this.syncInitiated) return false;

		this.fetch.request(this.configSetURL, {
			method: 'PUT',
			body: {
				added: this.configSelection.added,
				removed: this.configSelection.removed
			}
		}).then(() =>{
			this.showDependencyLoader = true;
			this.calculateDependencies();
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
	calculateDependencies(){
		this.fetch.request(`${this.configSetURL}/calculate-dependencies`, {
			method: 'PUT'
		}).then((res) =>{
			if(res.message === 'dependency_initiated'){
				this.checkDependencyStatus();
			}
			else if(res.message === 'dependency_already_in_progress'){
				this.showDependencyLoader = false;
				this.flashMessages.danger(this.intl.t('fs.instance_management.dependencies.in_progress'));
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	@action
	checkDependencyStatus(){
		this.fetch.request(`${this.configSetURL}/missing-dependency-response?page=1&per_page=30&dep_order_by=module_type&dep_order_type=desc`).then((res) =>{
			if(res.config_set_items){
				this.showDependencyLoader = false;
				if(res.config_set_items.length){
					this.showDependencyModal = true;
					this.dependencyItems = res.config_set_items;
					this.dependencyMeta = res.meta;
				}
				else{
					this.addDependencies();
				}
			}
			else if(res.resp_code === 'failed'){
				this.showDependencyLoader = false;
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
			else if(res.resp_code === 'not_found'){
				run.later(() => {
					this.checkDependencyStatus();
				}, 3000);
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	@action
	addDependencies(){
		this.fetch.request(`${this.configSetURL}/calculate-action-status`, {
			method: 'PUT'
		}).then((res) =>{
			if(res.message === 'action_status_initiated'){
				this.hasSelectedRows = false;
				this.flashMessages.success(this.intl.t('fs.instance_management.configurations.success_msg'));
				if(this.args.isMigratePage)
					this.router.transitionTo('admin.workspaces.migrate.config-sets.review', this.model.id);
				else
					this.router.transitionTo('admin.instance-management.config-sets.review', this.model.id);
			}
			else{
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}

	@action
	refreshConfigTable(){
		this.showDependencyModal = false;
		this.selectedModule = this.selectedModule;
	}
}
