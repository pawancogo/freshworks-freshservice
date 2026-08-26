import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import extendForMSP from 'freshservice/decorators/extend-for-msp';

export default class AppComponentsSubjectRequesterHoverCardComponent extends Component {
	@service currentAccount;
	@service router;

	hasHoverTarget = this.args.showIcon ?? true;

	get field() {
		return this.args.field || 'requester';
	}

	get fieldId() {
		return this.args.fieldId || 'requesterId';
	}

	get isVipUser() {
		let userData = this.args.model[this.field];
		return userData ? (userData.vipUser || userData.vip_user) : false;
	}

	get isPrimaryContactColumn() {
		return (
			this.currentAccount.msp && this.args.column?.name === 'primary_contact'
		);
	}
  
	@extendForMSP()
	get profileLink() {
		return this.isPrimaryContactColumn ? null : `/users/${this.args.id}`
	}
}