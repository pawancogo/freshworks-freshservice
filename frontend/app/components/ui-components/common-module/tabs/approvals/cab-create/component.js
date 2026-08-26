import Component from '@glimmer/component';

import { run } from '@ember/runloop';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { pluralize } from 'ember-inflector';
import { inject as service } from '@ember/service';

import { APPROVAL_ID_BY_KEY, APPROVAL_TYPES_ARRAY, API_URLS } from 'freshservice/constants/common/approvals';

const TOASTR_TIMEOUT = 30000;
const EMPTY_OPTION = {
	id: undefined,
	value: '',
	name: '--'
};

export default class EntityDetailsApprovalsCABCreateComponent extends Component {
	@service intl;
	@service store;
	@service fetch;
	@service currentUser;
	@service flashMessages;
	@service currentAccount;

	@tracked selectedCABGroup = null;
	@tracked CABMembersList = [];
	@tracked approvalTypes;
	@tracked noAgentsAvailable = false;

	approvals = this.store.peekAll('approval').filterBy(`${this.args.moduleName}Id`, this.model.displayId);
	approvalType = this.args.approvalType || 1;

	constructor() {
		super(...arguments);
		this.initApprovalTypes(this.approvalType);
		if (this.args.isCabApproval) {
			this.fetchCABGroups.perform()
		} else {
			this.CABMembersList = this.args.serviceOwners;
		}
	}

	get modalTriggerId () {
		return this.args.isCabApproval ? "[data-test-id='cab-request-btn']" : "[data-test-id='impact-service-btn']";
	}

	get model() {
		return this.args.model;
	}

	get isAllSelected() {
		return this.CABMembersList.every(member => member.selected);
	}

	get hasSelection() {
		return this.CABMembersList.some(member => member.selected);
	}

	get showApprovalTypes() {
		let selectedMembers = this.CABMembersList.filter(member => member.selected);
		let sentApprovals = this.approvals.filter(obj => obj.levelId === this.args.triggerableApprovalLevel);

		sentApprovals = sentApprovals.filter(approval => approval.status?.id !== APPROVAL_ID_BY_KEY['cancelled']);

		let noMembersSelected = selectedMembers.length === 0;
		let atLeastAMemberSelected = selectedMembers.length <= 1;
		let oneMemberSelected = selectedMembers.length === 1;
		let manyMembersSelected = selectedMembers.length > 1;

		if (noMembersSelected || 
					(atLeastAMemberSelected && sentApprovals.length === 0) || 
						(oneMemberSelected && sentApprovals.length === 1 && selectedMembers[0].id === sentApprovals[0].memberId)) {
			return false;
		} else if (manyMembersSelected || (sentApprovals.length > 0)) {
			return true;
		}

		return false;
	}

	get submitDisabled() {
		return !this.hasSelection || this.createApproval.isRunning;
	}

	@action
	initApprovalTypes(approvalType) {
		this.approvalTypes = APPROVAL_TYPES_ARRAY.map(approval => {
			if(+approval.id === approvalType) return { ...approval, checked: true };
			return { ...approval, checked: false }
		});
	}

	@action
	toggleSelectAll(e) {
		this.CABMembersList = this.CABMembersList.map(member => ({ ...member, selected: e.target.checked }));

		run.next(() => {
			let target = document.querySelector('.cab-select-all input');
			target && target.focus();
		});
	}

	@action
	onCabMemberSelect(selectedMember) {
		this.CABMembersList = this.CABMembersList.map(member => (member.id === selectedMember.id ? { ...member, selected: !member.selected } : member));

		if(!document.querySelectorAll('.cab-members-item-checkbox:checked').length) {
			this.initApprovalTypes(this.approvalType);
		}

		run.next(() => {
			let target = document.getElementById(`member-${selectedMember.id}`);
			target && target.focus();
		});
	}

	@action
	onApprovalSelect(selectedApproval) {
		this.approvalTypes = APPROVAL_TYPES_ARRAY.map(approval => (approval.id === selectedApproval.id ? { ...approval, checked: true } : {
			...approval, checked: false
		}));

		run.next(() => {
			let target = document.getElementById(`approval-${selectedApproval.id}`);
			target && target.focus();
		});
	}

	@action
	onCABGroupChange(option) {
		this.selectedCABGroup = option;

		if (this.selectedCABGroup.id) {
			this.fetchCABMembers.perform(this.selectedCABGroup.id);
		}
	}

	@action
	handleError() {
		this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'), { timeout: TOASTR_TIMEOUT });
	}

	@(task(function* () {
		yield this.fetch.request('cabs').then((resp) => {
			this.CABGroupList = [EMPTY_OPTION, ...resp.cabs];
		}).catch(this.handleError);
	}).drop()) fetchCABGroups;

	@(task(function* (cabId) {
		const fetchCABMembersUrl = this.intl.formatMessage(API_URLS.CAB_MEMBERS_FETCH_URL, { moduleName: pluralize(this.args.moduleName), changeId: this.model.displayId, cabId: cabId })

		yield this.fetch.request(fetchCABMembersUrl).then((resp) => {
			this.CABMembersList = resp.approval_agents.map(agent => ({ ...agent, selected: !agent.selected }));
			this.noAgentsAvailable = this.CABMembersList.length === 0;
		}).catch(this.handleError);
	}).drop()) fetchCABMembers;

	@(task(function* () {
		let approvalType = +this.approvalTypes.find(x => x.checked)?.id;

		yield this.model.requestApproval({
			approval_type: approvalType,
			notified_to: this.CABMembersList.filter(x => x.selected).map(x => x.id)
		}).then(({ approvals = [], meta = {} }) => {
			if (approvals?.length > 0) {
				this.store.pushPayload({ approvals });
				this.args.updateList(approvalType);
			}
			this.args.checkAndUpdateApprovalStatus?.(meta?.approval_status, meta?.triggerable_level);

			this.args.toggleCABCreateModal(this.args.isCabApproval);
			this.flashMessages.success(this.intl.t('fs.changes.approvals.sent'), { timeout: TOASTR_TIMEOUT });

			document.querySelector(this.modalTriggerId)?.focus();
		}).catch(this.handleError);
	}).drop()) createApproval;
}
