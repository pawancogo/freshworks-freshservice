import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import {
	APPROVAL_TYPE_BY_ID,
	APPROVAL_ID_BY_TYPE,
	APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';

export default class ModulePrintTicketComponent extends Component {

	@service intl;
	@service store;

	@tracked groupedApprovals;
	@tracked approvalsCount = 0;

	constructor() {
		super(...arguments);
		this.loadApprovalList.perform();
	}

	get model() {
		return this.args.model;
	}

	@(task(function* () {
		yield this.model.fetchApprovals().then((response) => {
			this.store.pushPayload({ approvals: response.approvals });
			let approvals = this.store.peekAll('approval').filterBy(`${this.args.config.module}Id`, this.model.displayId).sortBy('id');

			this.approvalsCount = approvals.length;
			this.groupedApprovals = this.groupApprovalsByLevel(approvals);
			this.args.setDependencyAsLoaded('approvals');
		});
	}).drop()) loadApprovalList;

	// To group approvals list by its level.
	groupApprovalsByLevel(approvals) {
		let groupedResults = approvals.reduce((res, approval) => {
			let levelId = approval.levelId;
			if(res[levelId])
				res[levelId].push(approval);
			else
				res[levelId] = [ approval ];
			return res;
		}, {});
		return groupedResults;
	}

	// Frames header for each approval level based on type
	@action
	approvalLevelHeader(approvals) {
		let approve = approvals[0];
		let nonCancelled = this.countNonCancelled(approvals);
		let approvalType = (approve.type && approve.type.id) ? APPROVAL_TYPE_BY_ID[approve.type.id] : 'everyone';
		let approvalNote = approvalType === APPROVAL_TYPE_BY_ID[4] ? "can_approve_reject" : "has_to_approve_note";
		let approvalTypeNote = this.intl.t(`fs.common.approval.types.${approvalType}`);

		if(nonCancelled <= 1) {
			approvalTypeNote = this.intl.t("fs.common.approval.following");
		}
		else if(approve.type === undefined || approve.type === '') {
			approvalTypeNote = this.intl.t("fs.common.approval.types.everyone");
		}
		else if(approve.type.id === APPROVAL_ID_BY_TYPE["anyone"]) {
			approvalTypeNote = this.intl.t("fs.common.approval.types.anyone");
		}
		else if(approve.type.id === APPROVAL_ID_BY_TYPE["first_responder"]) {
			approvalTypeNote = this.intl.t("fs.common.approval.types.first_responders");
		}
		return this.intl.t(`fs.common.approval.${approvalNote}`, { approvalType: approvalTypeNote });
	}

	// returns count of non cancelled approvals in the list passed.
	countNonCancelled(approvals) {
		let count = 0;
		approvals.forEach(function(app) {
			if(app.status.id !== APPROVAL_ID_BY_KEY['cancelled'])
				count = count + 1;
		});
		return count;
	}
}
