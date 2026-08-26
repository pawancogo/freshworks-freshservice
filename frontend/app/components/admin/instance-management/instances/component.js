import Component from '@glimmer/component';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { isArray } from '@ember/array';
import { inject as service } from '@ember/service';

export default class InstanceManagementInstancesComponent extends Component {
	@service flashMessages;
	@service currentUser;
	@service intl;

	@tracked instanceData = {};
	@tracked instanceFormType = 'clone';
	@tracked showInstanceModal = false;	
	@tracked showDeleteInstanceModal = false;
	@tracked showDowngradePreferenceModal = false;
	@tracked deleteInstanceName = '';

	get expiringInstances(){
		return this.args.clonedInstances.filter(instance => !!instance.deletion_scheduled_at);
	}

	get prodURL() {
		const prodInstance = this.args.clonedInstances.find(instance => instance.sourceAccountId === instance.clonedAccount?.id);
		const prodDomain = prodInstance?.clonedAccount?.full_domain;
		if (!prodDomain) return '';
		return 'https://' + prodDomain + window.location.pathname;
	}

	@action
	openInstanceModal(instance, type){
		if(this.args.createLimitExhausted && type === 'clone') return false;
		
		this.showInstanceModal = true;
		this.instanceFormType = type;
		this.instanceData = instance;
	}

	@action
	closeInstanceModal(){
		this.showInstanceModal = false;
	}

	@action
	openDeleteInstanceModal(instance, showModal = true){
		this.instanceData = instance;
		if (showModal) {
			this.deleteInstanceName = '';
			this.showDeleteInstanceModal = true;
		}
		else {
			this.deleteInstance(false);
		}
	}

	get deleteDisabled() {
		return this.deleteInstanceName !== this.instanceData.name;
	}

	@action
	deleteInstance(fromModal = true) {
		if (fromModal && this.deleteDisabled) return;
		this.instanceData.destroyRecord().then(() => {
			this.showDeleteInstanceModal = false;
			this.flashMessages.success(this.intl.t('fs.instance_management.instances.delete.success_msg'));
			this.args.refreshInstances(500);
		}).catch((e) => {
			if(isArray(e.errors) && (typeof e.errors[0] === 'object')) {
				this.flashMessages.danger(e.errors[0].detail ? e.errors[0].detail.message : e.errors[0].message);
			} else{
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
			}
		});
	}
}
