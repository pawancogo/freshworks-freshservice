import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { set, action } from '@ember/object';
import { isArray } from '@ember/array';
import { run } from '@ember/runloop';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';

export default class InstanceManagementInstancesFormComponent extends Component {
	@service store;
	@service intl;
	@service flashMessages;

	@tracked modelSchema = {};
	disableSubmitBtn = true;

	get formType(){
		return this.args.type;
	}

	get instance(){
		return this.args.instanceData;
	}

	constructor() {
		super(...arguments);

		if(this.formType === 'clone'){
			this.modelSchema = this.store.createRecord('cloned-instance', {
				name: '',
				description: '',
				cloneType: this.instance.cloneType,
				sourceAccountId: this.instance.clonedAccount?.id
			});
		}
		else{
			this.modelSchema = this.store.peekRecord('cloned-instance', this.instance.id);
		}
	}

	@action
	onFormInsert(){
		run.later(() => {
			document.querySelector('[name="cloned-instance[name]"]')?.focus();
		});
	}

	@action
	update(model, property, value) {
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
			let { validations } = yield model.validate();

			if(validations.isValid){
				set(this, 'disableSubmitBtn', true);
				yield model.save().then(() => {
					if (this.formType === 'clone'){
						this.flashMessages.success(this.intl.t('fs.instance_management.instances.create_success_msg', {name: model.name}));	
					}
					else{
						this.flashMessages.success(this.intl.t('fs.instance_management.instances.update_success_msg', {name: model.name}));
					}
					this.args.closeModal();
					this.args.refreshInstances(3000);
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
	}).drop()) saveInstance;
}
