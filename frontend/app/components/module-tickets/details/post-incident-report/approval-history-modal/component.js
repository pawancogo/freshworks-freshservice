import Component from '@glimmer/component';
import { action } from '@ember/object';

export default class PostIncidentReportApprovalHistoryModalComponent extends Component {
	get approvalsCount() {
		return this.args.approvalsCount || 0;
	}

	get canPerformAction() {
		return this.args.canPerformAction || false;
	}

	@action
	onApprovalUpdate() {
		if (this.args.onApprovalUpdate) {
			this.args.onApprovalUpdate();
		}
	}

	@action
	onCreateGroup() {
		if (this.args.onCreateGroup) {
			this.args.onCreateGroup();
		}
	}

	@action
	closeModal() {
		if (this.args.onClose) {
			this.args.onClose();
		}
	}
}
