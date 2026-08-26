import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';

import { inject as service } from '@ember/service';

import { APPROVAL_ID_BY_KEY, APPROVAL_KEY_BY_ID } from 'freshservice/constants/common/approvals';

export default class ModulePrintApprovalsRemarkComponent extends Component {
	@service intl;
	
	@tracked remarkKey;

	member = this.args.member;
	remark = this.args.remark;
	delegatee = this.args.delegatee;

	get memberName() {
		return this.member?.get('name');
	}

	get delegateeId() {
		return this.delegatee?.id;
	}

	get delegateeName() {
		return this.delegatee?.name;
	}

	constructor() {
		super(...arguments);
		this.setRemarkKey();
	}

	setRemarkKey() {
		if(this.delegateeId) {
			let key = (this.remark.status === APPROVAL_ID_BY_KEY['approved']) ? 'approved_by' : 'rejected_by';
			this.remarkKey = this.intl.t(`fs.common.approval.config.${key}`);
		} else {
			this.remarkKey = this.intl.t(`fs.common.approval.status.${APPROVAL_KEY_BY_ID[this.remark.status]}`);
		}
	}
}
