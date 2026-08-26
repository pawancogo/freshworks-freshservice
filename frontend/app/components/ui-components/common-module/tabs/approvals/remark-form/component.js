import Component from '@glimmer/component';

import { run } from '@ember/runloop';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';

import { openUrl, MODULE_URLS, buildUrl } from 'freshservice/utils/common';
import { APPROVAL_ID_BY_KEY } from 'freshservice/constants/common/approvals';
import { executeBROnApprovalStatusChange } from 'freshservice/utils/ticket-details-util';
import { SUPPORT_LOGIN_URL, UPDATE_APPROVAL_URL, UPDATE_APPROVAL_MODULE_URL } from 'freshservice/constants/app-components/summary-constants';

const REMARK_MSG_MIN_LENGTH = 1;

export default class UiComponentsCommonModuleTabsApprovalsRemarkFormComponent extends Component {
    @service intl;
    @service fetch;
    @service store;
    @service currentAccount;
    @service currentUser;
    @service flashMessages;
    @service('approval') approvalService;

    @tracked newApprovalStatus;
    @tracked remarkMsg             = "";
    @tracked showApprovalModal     = false;

    popperOptions = {
		modifiers: {
			computeStyle: {
				enabled: false
			},
			applyStyle: {
				enabled: true,
				fn: (data) => {
					this.setTooltipPosition(data);
				}
			}
		}
	};

    get model() {
        return this.args.model;
    }

	get modelName() {
		return this.model.constructor.modelName;
	}

	/**
	 * Always returns an array of approvals, regardless of input format.
	 * Accepts both @approval (single) and @approvals (single/array) arguments.
	 */
	get approvals() {
		// Always return array, regardless of input
		if (this.args.approval) {
			return Array.isArray(this.args.approval)
				? this.args.approval
				: [this.args.approval];
		}
		return [];
	}

    get forceAuth() {
        return this.model.forceAuthenticated && this.currentAccount.forceAuthnForPublicUrl;
    }

    get approvedStatus() {
        return APPROVAL_ID_BY_KEY['approved'];
    }

    get rejectedStatus() {
        return APPROVAL_ID_BY_KEY['rejected'];
    }

    get summaryModule() {
        return this.args.summaryModule;
    }

    get disabledSubmitBtn() {
        return this.requireRemark && this.remarkMsg.length < REMARK_MSG_MIN_LENGTH;
    }

    get requireRemark() {
        return this.newApprovalStatus === this.rejectedStatus;
    }

    get isRTL() {
		return this.currentUser.isRtl;
	}

    get isTypeApprove() {
        return this.newApprovalStatus === this.approvedStatus;
    }

    get hasParallelApprovalsFeature() {
        return this.currentAccount.hasTempFeature('parallel_approvals');
    }

	get hasMultipleApprovals() {
		return this.approvals.length > 1;
	}

	get apiUrls() {
        return {
            UPDATE_APPROVAL_URL,
            UPDATE_APPROVAL_MODULE_URL,
            ...(this.args.apiOverrides?.urls ?? {}),
        };
    }

    approvalBlock(e) {
        return e.target?.closest(this.summaryModule ? '.approval-data' : '.approval-item');
    }

    forceAuthLink() {
        return `request_details=/${MODULE_URLS[this.args.modelType]}/${this.model.displayId}`;
    }

	@(task(function* (approval) {
		let url = buildUrl(this.apiUrls.UPDATE_APPROVAL_URL, {
			moduleName: this.args.modelType,
			id: approval.id,
			...(this.args.apiOverrides?.params || {}),
		});
		if (this.hasParallelApprovalsFeature) {
			url = buildUrl(this.apiUrls.UPDATE_APPROVAL_MODULE_URL, {
				moduleName: this.args.modelType,
				displayId: this.model.displayId,
				id: approval.id,
				...(this.args.apiOverrides?.params || {}),
			});
		}
        let options = { method: 'PUT', body: { approval_status: this.newApprovalStatus, remark: this.remarkMsg }};

        yield this.fetch.request(url, options).then((resp) => {
            if(resp.approvals) {
                this.store.pushPayload({ approvals: resp.approvals });
                // model's approvalStatus should be updated upon approval status changes
                if(resp.meta?.approval_status && this.model.approvalStatus !== resp.meta.approval_status.toString()) {
                    this.store.pushPayload({ [this.args.modelType]: { id: this.model.id, approvalStatus: resp.meta.approval_status.toString() } });
                }
            } else if (resp.approval_chain) {
                // When parallel_approvals is enabled
                this.approvalService.updateApprovals(resp.approval_chain);
                if (resp.approval_chain.approval_status.toString() !== this.model.approvalStatus) {
                    this.store.pushPayload({ [this.args.modelType]: { id: this.model.id, approvalStatus: resp.approval_chain.approval_status.toString() } });
                }
            } else {
                this.newApprovalStatus = null;
            }

        });
	}).enqueue())
	updateApprovalStatusTask;

	@action
	async updateApprovalsStatuses() {
		const results = await Promise.allSettled(
			this.approvals.map(async (approval) => {
				try {
					await this.updateApprovalStatusTask.perform(approval);
					return { success: true, approval };
				} catch (error) {
					// Handle individual approval error
					this.approvalService.handleError(error);
					return { success: false, approval, error };
				}
			})
		);

		// Check if any approvals succeeded
		const successfulApprovals = results.filter(result =>
			result.status === 'fulfilled' && result.value.success
		);

		// If at least one approval succeeded, execute business rules and update UI
		if (successfulApprovals.length > 0) {
			executeBROnApprovalStatusChange(this.model);
			this.showApprovalModal = false;
			document.querySelector('.request-approval [role="button"]')?.focus();
		}
	}

    @action
    handleModal(e) {
        this.showApprovalModal = false;
        let container = this.approvalBlock(e);
        container?.querySelector(`.${this.isTypeApprove ? 'approve' : 'reject'}-btn`)?.focus();
    }

    @action
	setTooltipPosition(tooltipAttr) {
		let trigger = tooltipAttr.instance.reference;
		let content = tooltipAttr.instance.popper;
        
		content.style.top = `${trigger.offsetTop + 30}px`;
	}

    @action
    focusManageTop(e) {
        let container = this.approvalBlock(e);
        container?.querySelector(this.isTypeApprove ? '.btn-primary' : '.cancel')?.focus();
    }

    @action
    focusManageBottom(e) {
        let container = this.approvalBlock(e);
        container?.querySelector('textarea')?.focus();
    }

    @action
    updateApprovalStatusTrigger(status, e) {
        if(this.forceAuth) {
            openUrl(SUPPORT_LOGIN_URL, null, false, null, this.forceAuthLink());
        } else {
            this.newApprovalStatus = APPROVAL_ID_BY_KEY[status];
            this.showApprovalModal = true;

            run.next(() => {
                let container = this.approvalBlock(e);
                container?.querySelector('textarea')?.focus();
            });
        }
    }
}