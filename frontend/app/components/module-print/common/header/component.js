import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { SR_TYPES } from 'freshservice/constants/ticket';
import { APPROVAL_ID_BY_KEY, APPROVAL_TRANS_PATH_BY_ID } from 'freshservice/constants/common/approvals';

export default class ModulePrintHeaderComponent extends Component {

	@service intl;
	@service currentAccount;
	@service currentUser;

	model = this.args.model;

	get canShowStatus() {
		return this.args.config.module === 'change' ? true : SR_TYPES.includes(this.model.type);
	}

	get approvalStatusName() {
		return this.intl.t(APPROVAL_TRANS_PATH_BY_ID[this.model.approvalStatus || APPROVAL_ID_BY_KEY['not_requested']]);
	}

	get isSameUser() {
		return this.currentUser.userId == this.model.requestedFor?.id;
	}

	get requestedForName(){
		return this.isSameUser ? this.intl.t('fs.common.self') : this.model.requestedFor?.name;
	}

}
