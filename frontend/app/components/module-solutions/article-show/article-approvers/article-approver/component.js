import Component from '@ember/component';
import { get, computed } from '@ember/object';

const ICON_MAPPING = {
	0: 'process-circle',
	1: 'checkmark-circle',
	2: 'exclamation-circle',
	5: 'exclamation-circle'
};

const TEXT_MAPPING = {
	0: 'fs.common.approval.status.requested_text',
	1: 'fs.common.approval.status.approved',
	2: 'fs.common.approval.status.rejected_text',
	5: 'fs.common.approval.status.peer_responded'
};

export default Component.extend({
	classNames: ['article-approver'],

	getApprovalStatus: computed('approver.approvalStatus.name', function(){
		return `${get(this, 'approver.approvalStatus.name')}`;
	}),

	approvalStatus: computed('approver.approvalStatus.name', function(){

		const approvalStatusId = get(this, 'approver.approvalStatus.id');

		return {
			className: `ember-svg ${get(this, 'approver.approvalStatus.name')}`,
			text: TEXT_MAPPING[approvalStatusId],
			icon: ICON_MAPPING[approvalStatusId],
			id: approvalStatusId
		}
	}),

	actions: {
		show() {
			this.showRequestEdits(this.approver);
		}
	}
});
