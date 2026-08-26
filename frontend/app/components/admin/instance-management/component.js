import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { run } from '@ember/runloop';

export default class InstanceManagementComponent extends Component {
	@service store;
	@service currentAccount;
	@service flashMessages;
	@service router;
	@service intl;

	@tracked clonedInstances = [];
	@tracked currentInstance = {};

	@tracked disableConfigBtn = true;
	@tracked activeTabIndex = 0;
	@tracked availableClonesCount = 0;
	@tracked clonesLimit = 1;

	tabNames = ['index', 'config-sets', 'sync-history'];
	refreshCounter = 0;

    get breadcrumbs() {
		return  [
			{
				title: this.intl.t('fs.instance_management.title'),
				testId: 'instance-management-title'
			}
		];
	}

	get featureEnabled() {
		return this.currentAccount.hasFeature('instance_management_enable');
	}

	get isProdInstance(){
		return this.currentInstance?.sourceAccountId === this.currentInstance?.clonedAccount?.id;
	}

	get createLimitExhausted(){
		return this.availableClonesCount <= 0;
	}

	constructor() {
		super(...arguments);

		if(this.featureEnabled){
			this.activeTabIndex = this.tabNames.indexOf(this.args.currentTab);
			this.getClonedInstances.perform();
		}
	}

	@action
	onTabChange(name){
		this.router.transitionTo(`admin.instance-management.${name}`)
	}

	@action
	refreshInstances(delay = 10000){
		run.later(() => {
			this.getClonedInstances.perform(true);
		}, delay);
	}

	@(task(function* (refreshList) {
		yield this.store.query('cloned-instance', {}).then((data) => {
			this.currentInstance = data.find(instance => this.currentAccount.id === instance.clonedAccount?.id);
			this.clonedInstances = data.filter(instance => this.currentAccount.id !== instance.clonedAccount?.id);
			this.disableConfigBtn = !this.clonedInstances.some(instance => ['completed', 'account_created', 'meta_in_progress'].includes(instance.status));

			if(refreshList && this.refreshCounter !== 5){
				const hasPendingInstances = this.clonedInstances.find(instance => instance.status === 'in_progress');
				hasPendingInstances && this.refreshInstances();
				this.refreshCounter++
			}
			else{
				this.refreshCounter = 0;
			}
			this.clonesLimit = data.meta.clone_limit || 1;
			this.availableClonesCount = this.clonesLimit - this.clonedInstances.length;
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).restartable()) getClonedInstances;
}
