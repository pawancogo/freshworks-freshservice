import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { singularize } from 'ember-inflector';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import {
	API_URLS,
	APPROVAL_ID_BY_KEY,
	APPROVAL_KEY_BY_ID,
	APPROVAL_TRANS_PATH_BY_ID } from 'freshservice/constants/common/approvals';

export default class AppComponentsTcprCommonSummaryApprovalsComponent extends Component {
	@service intl;
	@service fetch;
	@service store;
	@service currentAccount;
	@service currentUser;
	@service flashMessages;
	@service('sockets.advanced-auto-refresh') advancedAutoRefresh;

	constructor() {
		super(...arguments);
		if(this.notAssumedUser && this.model.isActive) {
			this.fetchApproval.perform();
		}
	}

	get autoRefreshLastUpdate() {
		return this.advancedAutoRefresh.lastUpdate;
	}

	get approvalsServiceEnabled() {
		return this.currentAccount.hasTempFeature('approvals_writes_to_service');
	}

	get hasParallelApprovalsFeature() {
		return this.currentAccount.hasTempFeature('parallel_approvals');
	}

	@action
	autoRefreshCB() {
		if (this.autoRefreshLastUpdate?.approvalStatus || this.autoRefreshLastUpdate?.status) {
			this.fetchApproval.perform();
		}
	}

	get approvalModelId() {
		return `${singularize(this.modelType)}Id`;
	}

	get approval() {
		const pendingApprovals = this.store.peekAll('approval').filter(approval => (approval[this.approvalModelId] === this.model.displayId && approval.memberId === this.currentUser.userId && APPROVAL_ID_BY_KEY['requested'] === approval.status?.id));
		if (this.hasParallelApprovalsFeature && pendingApprovals?.length > 1) {
			// When parallel_approvals is enabled, if there are more than one pending approvals, the approve or reject CTA should be hidden within the summary box.
			return null;
		} else {
			return pendingApprovals?.[0];
		}
	}

	get model() {
		return this.args.model;
	}

	get modelType() {
		return this.args.modelType;
	}

	get notAssumedUser() {
		return !this.currentUser.isAssumedUser;
	}

	get actionableApproval() {
		return APPROVAL_ID_BY_KEY['requested'] === this.approval?.status?.id && !this.model.archived;
	}

	get approvalStatusClass() {
		return APPROVAL_KEY_BY_ID[parseInt(this.model.approvalStatus) || APPROVAL_ID_BY_KEY['not_requested']];
	}

	get approvalStatusName() {
		return this.intl.t(APPROVAL_TRANS_PATH_BY_ID[this.model.approvalStatus || APPROVAL_ID_BY_KEY['not_requested']]);
	}

	get queryApproval() {
		return (this.notAssumedUser && this.model.isActive && this.approval) ? true : false
	}

	@task(function* () {
		let url = this.intl.formatMessage(API_URLS.QUERY, { 
			module: this.modelType,
			item_id: this.model.displayId
		});
		yield this.fetch.request(url, { method: 'GET' }).then((resp) => {
			const approvals = this.approvalsServiceEnabled ? resp?.approvals : (resp?.approval ? [resp.approval] : []);
			if (approvals?.length) {
				this.store.pushPayload({ approvals });
			}
		}).catch(() => {
			this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
		});
	}).drop() fetchApproval;
}
