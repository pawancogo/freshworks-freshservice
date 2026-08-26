import Component from '@glimmer/component';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';
import { openUrl, buildUrl } from 'freshservice/utils/common';
import { executeBROnApprovalStatusChange } from 'freshservice/utils/ticket-details-util';
import {
    TOOLTIP_DELAY,
    APPROVAL_ID_BY_KEY,
    APPROVAL_ID_BY_TYPE,
    APPROVAL_SVG_NAME_BY_ID,
    APPROVAL_TRANS_TYPE_BY_ID,
    HIDE_APPROVAL_CONTENT,
    API_URLS,
} from 'freshservice/constants/common/approvals';

const ANYONE = APPROVAL_ID_BY_TYPE['anyone'];
const EVERYONE = APPROVAL_ID_BY_TYPE['everyone'];
const MAJORITY = APPROVAL_ID_BY_TYPE['majority'];
const FIRST_RESPONDER = APPROVAL_ID_BY_TYPE['first_responder'];

const APPROVED = APPROVAL_ID_BY_KEY['approved'];
const PEER_RESPONDED = APPROVAL_ID_BY_KEY['peer_responded'];

export default class EntityDetailsApprovalsShowComponent extends Component {
    @service intl;
    @service store;
    @service fetch;
    @service moment;
    @service currentUser;
    @service currentAccount;
    @service flashMessages;
    @service dateTimeFormats;
    @service('approval') approvalService;

    @tracked renderApprovalContent = false;

    get isModernUI() {
        return window.mode === 'modern-ui';
    }

    editEntityAllowed = this.args.editEntityAllowed;
    tooltipDelay = TOOLTIP_DELAY;

    get model() {
        return this.args.model;
    }

    get modelType() {
        return this.args.modelType;
    }

    get approval() {
        return this.args.approval;
    }

    get allowSendApprovalReminder() {
        return this.editEntityAllowed() && !this.model.archived;
    }

    get notAssumedUser() {
        return !this.currentUser.isAssumedUser;
    }

    get isRequestedOrCancelled() {
        return this.approval.status.id === APPROVAL_ID_BY_KEY['requested'] || this.approval.status.id === APPROVAL_ID_BY_KEY['cancelled'];
    }

    get canShowDelegateBanner() {
        return this.currentAccount.delegateEobEof && (this.approval.status.id === APPROVAL_ID_BY_KEY['requested']) && this.approval.delegatee?.id;
    }

    get hasParallelApprovalsFeature() {
        return this.currentAccount.hasTempFeature('parallel_approvals');
    }

    get isApprovalContentHidden() {
        return HIDE_APPROVAL_CONTENT.includes(this.model?.constructor?.modelName);
    }

    get isApprovalContentVisible() {
        return this.renderApprovalContent && !this.isApprovalContentHidden;
    }

    get apiUrls() {
        return {
            ...API_URLS,
            ...(this.args.apiOverrides?.urls || {}),
        };
    }

    get apiParams() {
        return {
            module: this.modelType,
            item_id: this.model.displayId,
            id: this.approval?.id,
            ...(this.args.apiOverrides?.params || {}),
        };
    }

    dateTimeFormat(dateTime) {
        let format = this.dateTimeFormats.getFormat['dateTimeAtWithoutSecsAt'];
        format = format.replace(' YYYY', '');
        return TimeUtil.formatDate(dateTime, format, this.moment);
    }

    updateUrl(url) {
        return this.intl.formatMessage(url, { 
            module: this.modelType,
            item_id: this.model.displayId,
            id: this.approval.id
        });
    }

    @action
    allowApprovalAction(approval) {
        return ((this.currentUser.userId === approval.memberId) || (this.currentUser.userId === approval.delegatee?.id)) && !this.model.spam && !this.model.archived;
    }

    @action
    allowCancelAction(approval) {
        return !this.model.archived
        && this.editEntityAllowed() 
        && ((this.currentUser.userId === approval.userId) || (this.args.hasCancelApprovalPermission()));
    }

    @action
    approverProfileLink(approverId) {
        openUrl('users', approverId, false);
    }

    @action
    getDefaultApprovalSvgName(id) {
        return APPROVAL_SVG_NAME_BY_ID[id];
    }

    @action
    getApprovalSvgName(approvalObj) {
        let levelStatus = approvalObj.approvalLevelStatus;
        if (this.hasParallelApprovalsFeature) {
            return APPROVAL_SVG_NAME_BY_ID[PEER_RESPONDED][levelStatus === APPROVED ? 1 : 0];
        }

        let typeId = approvalObj.type?.id || EVERYONE;

        if(typeId === EVERYONE) {
            return APPROVAL_SVG_NAME_BY_ID[PEER_RESPONDED][0];
        } else if(typeId === ANYONE) {
            return APPROVAL_SVG_NAME_BY_ID[PEER_RESPONDED][1];
        } else if (typeId === MAJORITY || typeId === FIRST_RESPONDER) {
            if(levelStatus === APPROVED) {
                return APPROVAL_SVG_NAME_BY_ID[PEER_RESPONDED][1];
            }
            return APPROVAL_SVG_NAME_BY_ID[PEER_RESPONDED][0];
        }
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

    @action
    showApprovalContentTrigger() {
        this.renderApprovalContent = !this.renderApprovalContent;
    }

    // Update approval store and trigger respective callbacks to Approvals list.
    updateCurrentApproval(resp, operation, dropdown) {
        if (resp.approval_chain) {
            // Cancel will have `approval_chain` in response when parallel_approvals is enabled
            this.args.updateApprovalGroupList(resp.approval_chain);
        } else {
            let approval = resp.approval;
            this.store.pushPayload({ approvals: [approval] });
        }
        if(operation === 'resend') {
            if(!this.hasParallelApprovalsFeature && this.args.isPublicUrlRestricted && !this.renderApprovalContent) {
                this.showApprovalContentTrigger();
            }
        } else {
            // cancel operation alone comes here.
            if(resp.meta?.approval_status !== null && resp.meta?.approval_status !== undefined) {
                if(resp.meta?.approval_status.toString() !== this.model.approvalStatus) {
                    this.args.updateApprovalStatus(resp.meta.approval_status);
                }
            } else if (resp.approval_chain && resp.approval_chain.approval_status.toString() !== this.model.approvalStatus) {
                // When parallel_approvals is enabled
                this.args.updateApprovalStatus(resp.approval_chain.approval_status);
            }
            executeBROnApprovalStatusChange(this.model);
        }
        dropdown.actions.close();
    }

    // Resend reminder and Cancel approval action comes here
    @(task(function* (dropdown, operation) {
        if(operation === 'resend') {
            let url = buildUrl(this.apiUrls.RESEND, this.apiParams);
            yield this.fetch.request(url, { method: 'PUT' }).then((resp) => {
                this.updateCurrentApproval(resp, operation, dropdown);
            }).catch(() => {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
            })
        } else {
            // cancel operation alone comes here.
            let url = buildUrl(this.apiUrls.CANCEL, this.apiParams);
            yield this.fetch.request(url, { method: 'PUT' }).then((resp) => {
                if (this.hasParallelApprovalsFeature) {
                    this.flashMessages.success(this.intl.t('fs.common.approval.cancel_approval_success'));
                }
                this.updateCurrentApproval(resp, operation, dropdown);
            }).catch((error) => {
                if (this.hasParallelApprovalsFeature) {
                    this.approvalService.handleError(error);
                } else {
                    this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
                }
            })
        }
    }).drop()) performAction;
}