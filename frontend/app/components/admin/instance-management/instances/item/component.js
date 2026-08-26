import moment from 'moment';
import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { computed } from '@ember/object';

export default class InstanceManagementInstancesItemComponent extends Component {
	
	@service currentAccount;
	@service currentUser;

	@computed('args.instance')
	get instance(){
		return this.args.instance;
	}

	get isCurrentInstance(){
		return this.currentAccount.id === this.instance.clonedAccount?.id;
	}

	get isProdInstance(){
		return this.instance.sourceAccountId === this.instance.clonedAccount?.id;
	}

	get allowEdit(){
		return this.currentUser.isPlayGod && !this.prodInOtherInstance;
	}

	get prodInOtherInstance(){
		return this.isProdInstance && !this.isCurrentInstance;
	}

	get instanceTypeClass(){
		return this.prodInOtherInstance ? 'prod-instance' : '';
	}

	get currentIsProdClass(){
		return (this.isProdInstance && this.isCurrentInstance) ? 'current-prod-instance' : '';
	}

	get isInProgress(){
		return (!this.instance.status || ['in_progress', 'created'].includes(this.instance.status));
	}

	get hasError(){
		return this.instance.status === 'creation_error';
	}

	get isCompleted(){
		return ['completed', 'account_created', 'meta_in_progress'].includes(this.instance.status);
	}

	get expiryIn(){
		const expiryDate = this.instance.deletion_scheduled_at;
		if (expiryDate) {
			const startDate = moment(expiryDate).startOf('day');
			const endDate = moment().startOf('day');
			return Math.max(startDate.diff(endDate, 'days'), 0);
		}
		return -1;
	}

	get instanceStatusClass(){
		switch (this.instance.status) {
			case 'completed':
			case 'account_created':
			case 'meta_in_progress':
				return ''

			case 'in_progress':
				return 'in-progress'

			case 'create_error':
			case 'creation_error':
			case 'destroy_error':
				return 'create-error'

			default:
				return 'in-progress'
		}
	}

	get instanceClasses(){
		return `${this.instanceTypeClass} ${this.instanceStatusClass} ${this.currentIsProdClass}`;
	}

	constructor() {
		super(...arguments);
	}
}
