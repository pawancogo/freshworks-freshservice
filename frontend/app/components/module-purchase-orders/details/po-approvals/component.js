import Component from '@glimmer/component';
import { get, computed, set,action, setProperties	 } from '@ember/object';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { openUrl } from 'freshservice/utils/common';
import { not } from '@ember/object/computed';
import { getOwner } from '@ember/application';
import EmberObject from '@ember/object';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';

import {
	APPROVALTYPES,
	APPROVALSTATUS,
	APPROVALSTATUSBYKEY,
	APPROVALKEYBYSTATUS,
	STATUSCODES } from 'freshservice/constants/purchase-orders/details';

let rejectionModel = EmberObject.extend({
	remarks: '',
	hasDirtyAttributes: true
});
export default class PoApprovals extends Component {
	@service fetch;
	@service store;
	@service flashMessages;
	@service intl;
	@service currentUser;
	
	@tracked approvalRemark =  null;
	@tracked requestApprovalsTrigger = false;
	@tracked createTrigger = false;
	@tracked approveModal;
	@tracked rejectModal;

	approvalTypes = APPROVALTYPES;
	approvalStatusByKey = APPROVALSTATUSBYKEY;
	approvalKeyByStatus = APPROVALKEYBYSTATUS;
 

	
	get purchaseOrder() {
		return this.args.model.purchaseOrder;
	}

    @computed('purchaseOrder.approvals')
	get approvals() {
		return this.purchaseOrder.approvals;
	}

	get statusActions() {
		return this.purchaseOrder.statusActions
	}
	
	@computed('rejectionModel.remarks')
	get disableRejectButton() {
		if (get(this, 'rejectionModel.remarks')) {
			return false;
		}
		return true;
	}

    @computed('approvals')
	get noApprovalsFound() {
		return this.approvals && this.approvals.levels.length > 0 ? false : true;
	}
    @computed('approvals')
	get currentLevelApprovalType() {
		let currentLevel = this.approvals && this.approvals.current_level;
		return !this.noApprovalsFound && this.approvals.levels[currentLevel - 1]['approval_type'];
	}

    @computed('approvals')
	get approvalType() {
		return !this.noApprovalsFound ? this.currentLevelApprovalType : 1;
	}

    @computed('approvals')
	get currentApprovalType() {
		return !this.noApprovalsFound ? this.approvalTypes[this.currentLevelApprovalType].value : this.approvalTypes['1'].value;
	}

    @computed('approvalModel.approvers.[]', 'approvals')
	get disableApprovalTypeSelect() {
		if(this.approvalModel.approvers && this.approvalModel.approvers.length > 1) return false;
		else if(this.approvals && STATUSCODES[this.approvals.status]['key'] === 'pending_approval') return false;
		else return true;
	}

	@not('approvalModel.approvers.length')
	disableAddApproval

	constructor() {
		super(...arguments);
		set(this, 'rejectionModel', rejectionModel.create(getOwner(this).ownerInjection()));
		set(this, 'hosturl', this.fetch.host);
		set(this, 'approvalModel', get(this, 'store').createRecord('approval'));
		this.fetchApprovals();
	}

	fetchApprovals(refreshRoute) {
		if(refreshRoute) getOwner(this).lookup("route:purchase_orders.show").refresh();
		this.purchaseOrder.getAllApprovals().then((data) => {
			set(this, 'purchaseOrder.approvals', data);
		});
	}

    @(task(function* () {
		let errorMsg = '';
		let payload = {
			itil_approval: {
				approval_status: 1,
				remark: this.approvalRemark
			}
		}
		let options = {
			method: 'PUT',
			body: payload
		};

		let url = `/public/approvals/token?value=${this.currentApproval.member.member_token}`;
		let isPublicUrl = true;
		try {
			yield this.fetch.request(url, options, isPublicUrl);
			this.fetchApprovals(true);
			this.approveModal = false;
			this.approvalRemark  = null;
			this.flashMessages.success(this.intl.t('fs.purchase_orders.details.approved_success'));
		}
		catch {
			errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		}
	}).drop())
	approveAction

    @(task(function* () {
		let errorMsg = '';
		let payload = {
			itil_approval: {
				approval_status: 2,
				remark: get(this,'rejectionModel.remarks')
			}
		}
		let options = {
			method: 'PUT',
			body: payload
		};

		let url = `/public/approvals/token?value=${this.currentApproval.member.member_token}`;
		let isPublicUrl = true;
		try {
			yield get(this, 'fetch').request(url, options, isPublicUrl);
			this.fetchApprovals(true);
			this.rejectModal = false;
			set(this, 'rejectionModel.remarks', '');
			this.flashMessages.success(this.intl.t('fs.purchase_orders.details.rejected_success'));
		}
		catch {
			errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		}
	}).drop())
	rejectAction


	@action
	getStatusIcon(approvalStatus) {
		return APPROVALSTATUS[approvalStatus] ? APPROVALSTATUS[approvalStatus].icon : ''
	}

	@action
	closeApprovalModal(){
		this.approveModal = false;
	}

	@action
	getStatusClass(approvalStatus) {
		return APPROVALSTATUS[approvalStatus] ? APPROVALSTATUS[approvalStatus].class : '';
	}

	@action
	getStatusText(approvalStatus) {
		let statusText = this.intl.t(`fs.purchase_orders.details.${approvalStatus}`);
		return statusText;
	}

	@action
	getApprovalStatusText(level, approvalObj) {
		let statusText = '';
		let { first_responder, response_time } = approvalObj.response_details;
		let {approval_status: approvalStatus, approval_type: approvalType} = level;

		if(this.approvalStatusByKey[approvalStatus] === 'approved') {
			statusText = this.approvalTypes[approvalType].key == 'majority' ? 'approved_by_majority' : 'already_approved';
		} else {
			statusText = this.approvalTypes[approvalType].key == 'majority' ? 'rejected_by_majority' : 'already_rejected';
		}
		return this.intl.t(`fs.common.approval.${statusText}`, {
			user: first_responder,
			responseTime: response_time
		});
	}

	@action
	updateApprovalType(approvalType, dropdown) {
		set(this,'approvalType', parseInt(approvalType));
		set(this,'currentApprovalType', this.approvalTypes[approvalType].value);
		dropdown.actions.close();
	}

	@action
	approve(approvalObj) {
		this.rejectModal = false;
		this.approveModal = true;
		set(this,'currentApproval', approvalObj);
	}

	@action
	requestApproval() {
		let errorMsg = '';
		let approverIds = this.approvalModel.approvers.map(element => {
			return element.id;
		});
		this.purchaseOrder.requestApproval({
			'approvers_ids': approverIds,
			'approval_type': get(this, 'approvalType')
		}).then((data) => {

			setProperties(this, {
				createTrigger: false,
				approvalModel: {}
			});

			this.flashMessages.success(this.intl.t('fs.purchase_orders.details.approval_request_success'));
			getOwner(this).lookup("route:purchase_orders.show").refresh();
			set(this, 'purchaseOrder.approvals', data);
			this.requestApprovalsTrigger = !this.requestApprovalsTrigger;
		}).catch(() => {
			errorMsg = this.intl.t('fs.errors.something_went_wrong');
			this.flashMessages.danger(errorMsg);
		});
	}

	@action
	cancelApproval() {
		this.approvalModel.approvers = A([]);
		this.requestApprovalsTrigger = !this.requestApprovalsTrigger;
	}

	@action
	cancel(approval) {
		let errorMsg = '';
		let options = {
			method: 'PATCH'
		};

		let url = `purchase_orders/${this.purchaseOrder.id}/cancel_approval/${approval.id}`;
		get(this, 'fetch').request(url, options)
			.then((data) => {
				this.flashMessages.success(this.intl.t('fs.purchase_orders.details.cancel_success'));
				getOwner(this).lookup("route:purchase_orders.show").refresh();
				set(this,'purchaseOrder.approvals', data);
			}).catch(() => {
				errorMsg = this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(errorMsg);
			});
	}

	@action
	remind(approval) {
		let errorMsg = '';
		let options = {
			method: 'PATCH'
		};

		let url = `purchase_orders/${this.purchaseOrder.id}/resend_approval/${approval.id}`;

		get(this, 'fetch').request(url, options)
			.then(() => {
				set(approval, 'reminderSent', true);
				this.flashMessages.success(this.intl.t('fs.purchase_orders.details.reminder_success'));
			}).catch(() => {
				errorMsg = this.intl.t('fs.errors.something_went_wrong');
				this.flashMessages.danger(errorMsg);
			});
	}

	@action
	reject(approvalObj) {
		this.approveModal = false;
		this.rejectModal = true;
		set(this,'currentApproval', approvalObj);
	}

	@action
	openUserDetailPage(id) {
		openUrl('users', id, true);
		return;
	}
}