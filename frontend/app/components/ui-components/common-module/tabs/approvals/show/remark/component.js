import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import {
    APPROVAL_ID_BY_KEY,
    APPROVAL_KEY_BY_ID,
    APPROVAL_SVG_NAME_BY_ID } from 'freshservice/constants/common/approvals';

export default class EntityDetailsApprovalsShowRemarkComponent extends Component {
    @service intl;
    @service store;
    @service moment;
    @service flashMessages;
    @tracked remarkKey;

    member = this.args.member;
    remark = this.args.remark;
    approvalId = this.args.approvalId;
    statusId = this.args.statusId;
    remarkIndex = this.args.remarkIndex;
    tooltipDelay = this.args.tooltipDelay;
    delegatee = this.args.remark.delegatee;
    userProfileLink = this.args.approverProfileLink;

    constructor() {
        super(...arguments);
        this.setRemarkKey();
    }

    get memberId() {
        return this.member?.get('id');
    }

    get memberName() {
        return this.member?.get('name');
    }

    @action
    pushRemarksApprovalId() {
        return (this.remarkIndex === 0 && this.statusId !== 0) ? true : false;
    }

    getApprovalSvgName(status) {
        return APPROVAL_SVG_NAME_BY_ID[status];
    }

	get shouldShowMessageButton() {
		return (
			!this.args.isApprovalContentHidden &&
			this.pushRemarksApprovalId() === true &&
			this.args.isPublicUrlRestricted
		);
	}

    setRemarkKey() {
        if(this.delegatee?.id) {
            let key = (this.remark.status === APPROVAL_ID_BY_KEY['approved']) ? 'approved_by' : 'rejected_by';
            this.remarkKey = this.intl.t(`fs.common.approval.config.${key}`);
        } else {
            this.remarkKey = this.intl.t(`fs.common.approval.status.${APPROVAL_KEY_BY_ID[this.remark.status]}`);
        }
    }
}