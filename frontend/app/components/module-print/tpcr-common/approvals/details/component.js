import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';

import {
	APPROVAL_ID_BY_KEY,
	APPROVAL_ID_BY_TYPE,
	APPROVAL_TRANS_TYPE_BY_ID } from 'freshservice/constants/common/approvals';

const ANYONE = APPROVAL_ID_BY_TYPE['anyone'];
const EVERYONE = APPROVAL_ID_BY_TYPE['everyone'];
const MAJORITY = APPROVAL_ID_BY_TYPE['majority'];
const FIRST_RESPONDER = APPROVAL_ID_BY_TYPE['first_responder'];

export default class ModulePrintApprovalsDetailsComponent extends Component {
	@service intl;
	@service moment;
	@service dateTimeFormats;

	get peerResponded() {
		return APPROVAL_ID_BY_KEY['peer_responded'];
	}

	get approval() {
		return this.args.approval;
	}

	get isRequestedOrCancelled() {
		return this.approval.status.id === APPROVAL_ID_BY_KEY['requested'] || this.approval.status.id === APPROVAL_ID_BY_KEY['cancelled'];
	}

	dateTimeFormat(dateTime) {
		let format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
		format = format.replace(' YYYY', '');
		return TimeUtil.formatDate(dateTime, format, this.moment);
	}

	// Translated Status value of approval is generated here.
	@action
	getApprovalStatusText(approval) {
		let actedBy = "";
		let actionDateTime = "";
		let levelStatus = approval.approvalLevelStatus;
		let typeId = approval.type?.id || EVERYONE;

		if(approval.responseDetails?.response_time)
			actionDateTime = this.dateTimeFormat(approval.responseDetails.response_time);

		if(approval.responseDetails?.first_responder)
			actedBy = approval.responseDetails.first_responder;

		if(typeId === ANYONE || typeId === EVERYONE) {
			return this.intl.t(APPROVAL_TRANS_TYPE_BY_ID[typeId], { user: actedBy, responseTime: actionDateTime });
		}
		else if(typeId === MAJORITY || typeId === FIRST_RESPONDER) {
			if(levelStatus === 1) {
				return this.intl.t(APPROVAL_TRANS_TYPE_BY_ID[typeId][1], { user: actedBy, responseTime: actionDateTime });
			} else {
				return this.intl.t(APPROVAL_TRANS_TYPE_BY_ID[typeId][2], { user: actedBy, responseTime: actionDateTime });
			}
		}
	}

}
