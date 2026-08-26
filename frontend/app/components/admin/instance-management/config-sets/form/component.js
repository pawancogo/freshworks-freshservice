import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { isArray } from '@ember/array';
import { set, action } from '@ember/object';
import { htmlSafe } from '@ember/template';
import { GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID } from 'freshservice/constants/workspace/common';

export default class InstanceManagementConfigSetsFormComponent extends Component {
	@service intl;
	@service store;
	@service router;
	@service flashMessages;
	@service currentAccount;

	@tracked modelSchema = {}
	@tracked targetInstances = [];

	isEditForm = this.args.type === 'edit';
	disableSubmitBtn = true;

	get isMigratePage(){
		return this.args.isMigratePage;
	}

	get primaryWorkspaceName(){
		return this.store.peekAll('workspace').findBy('primary', true);
	}

	get sourceName(){
		return this.isMigratePage ? this.primaryWorkspaceName.name : this.currentAccount.accountName; 
	}

	constructor() {
		super(...arguments);
		if(this.isEditForm){
			this.modelSchema = this.args.formData;
			if(this.isMigratePage){
				set(this.modelSchema, 'targetWorkspaceId', this.store.peekRecord('workspace', this.modelSchema.targetWorkspaceId)); // selected option
				set(this.modelSchema, 'isMigratePage', true);
			}
			else{
				const targetAccount = {
					id: this.modelSchema.targetAccountId,
					name: this.modelSchema.targetAccountName
				}
				set(this.modelSchema, 'targetInstanceId', targetAccount); // selected option
			}
		}
		else{
			this.modelSchema = this.store.createRecord('config-set');
			if(this.isMigratePage){
				this.targetInstances = this.store.peekAll('workspace').toArray().filter(obj => ![GLOBAL_WORKSPACE_DISPLAY_ID, PRIMARY_WORKSPACE_DISPLAY_ID].includes(+obj.id));
				set(this.modelSchema, 'isMigratePage', true);
				
				// select first option if it has only one
				if(this.targetInstances.length === 1){
					set(this.modelSchema, 'targetWorkspaceId', this.targetInstances[0]);
				}
			}
			else{
				this.targetInstances = this.args.instances.filter(obj => obj.status === 'completed');

				// select first option if it has only one
				if(this.targetInstances.length === 1){
					set(this.modelSchema, 'targetInstanceId', this.targetInstances[0]);
				}
			}
		}
		this.showDescription = !!this.modelSchema.description;
	}

	@action
	onFormInsert(){
		run.later(() => {
			document.querySelector('[name="config-set[name]"]')?.focus();
		});
	}

	@action
	update(model, property, value) {
		if((property === 'targetInstanceId' || property === 'targetWorkspaceId') && model[property]?.id === value?.id) return;
		set(this, 'disableSubmitBtn', false);
		set(model, property, value);
	}

	@action
	onCloseModal(){
		if(this.modelSchema.hasDirtyAttributes){
			this.modelSchema.rollbackAttributes();
		}
		this.args.closeModal();
	}

	@(task(function* (model) {
		if(model?.hasDirtyAttributes){
			if(this.isMigratePage){
				set(model, 'targetInstanceId', this.currentAccount.instanceId);
			}
			let { validations } = yield model.validate();

			if(validations.isValid){
				set(this, 'disableSubmitBtn', true);

				yield model.save().then(() => {
					if(this.isEditForm){
						this.flashMessages.success(htmlSafe(this.intl.t('fs.instance_management.config_set.update_success_msg', {name: model.name})));
						this.args.closeModal(true);
					}
					else{
						this.flashMessages.success(htmlSafe(this.intl.t('fs.instance_management.config_set.create_success_msg', {name: model.name})));
						this.args.closeModal();
						if(this.isMigratePage)
							this.router.transitionTo('admin.workspaces.migrate.config-sets.show', model.id);
						else
							this.router.transitionTo('admin.instance-management.config-sets.show', model.id);
					}
				}).catch(e => {
					set(this, 'disableSubmitBtn', false);
					if(isArray(e.errors) && (typeof e.errors[0] === 'object')) {
						this.flashMessages.danger(e.errors[0].detail ? e.errors[0].detail.message : e.errors[0].message);
					}
					else{
						this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
					}
				});
			}
		}	
	}).drop()) saveConfigSet;
}
