import Service, { inject as service } from '@ember/service';
export default class ApprovalService extends Service {
    @service store;
    @service intl;
    @service flashMessages;
    @service currentAccount;

    updateCallback = null;

    get hasParallelApprovalsFeature() {
        return this.currentAccount.hasTempFeature('parallel_approvals');
    }

    setUpdateHandler(callback) {
        this.updateCallback = callback;
    }

    resetUpdateHandler() {
        this.updateCallback = null;
    }

    updateApprovals(updatedApprovalChain) {
        if (this.updateCallback) {
            this.updateCallback(updatedApprovalChain);
        } else {
            // If no callback is present, update the store directly.
            // This occurs when the Approvals tab is not the active tab.
            this.pushApprovalsToStore([updatedApprovalChain]);
        }
    }

    pushApprovalsToStore(approvalChains) {
        approvalChains.forEach((approvalChain) => {
            approvalChain.approval_groups.forEach((group) => {
                // Push approvals in the group to store
                this.store.pushPayload({ approvals: group.approvals });
                // Fetch pushed approvals from store and update it in approvalChains
                const approvalIds = group.approvals.map((approval) => String(approval.id));
                const approvalsFromStore = this.store.peekAll('approval').filter((approval) =>
                    approvalIds.includes(approval.id)
                );
                group.approvals = approvalsFromStore;
            });
        });
        return approvalChains;
    }

    handleError(error) {
        const err = error?.errors?.[0];
        if (this.hasParallelApprovalsFeature && err?.code === 'invalid_value' && err.field === 'status') {
            this.flashMessages.danger(this.intl.t('fs.common.approval.approval_processed'));
        } else {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        }
    }
}
