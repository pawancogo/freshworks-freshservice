import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { task } from 'ember-concurrency';
import { pluralize } from 'ember-inflector';
import { tracked } from '@glimmer/tracking';
import {
	APPROVAL_KEY_BY_ID,
	APPROVAL_TYPE_BY_ID,
	APPROVAL_GROUP_SVG_TYPE_BY_ID,
	APPROVAL_TRANS_PATH_BY_KEY,
	API_URLS,
} from 'freshservice/constants/common/approvals';
import { buildUrl } from 'freshservice/utils/common';
export default class EntityDetailsApprovalsGroupComponent extends Component {

    @service intl;
    @service fetch;
    @service intl;
    @service flashMessages;
    @service('approval') approvalService;

    @tracked showCancelApprovalConfirmation = false;

    // The group approval type is an integer, mapped to a string based on its index (e.g., APPROVAL_KEY_BY_TYPE[1] = "everyone").
    // APPROVAL_GROUP_SVG_TYPE_BY_ID[1] = "fs.common.approval.group_types.everyone"
    get approvalGroupTypeHeader() {
        let approvalGroupTypeId = this.args.group.approval_type;
        let approvalType = APPROVAL_TYPE_BY_ID[approvalGroupTypeId];
        let anyOneApproval = APPROVAL_TYPE_BY_ID[2];
        let majorityApproval = APPROVAL_TYPE_BY_ID[4];
        let approvalNote = [anyOneApproval, majorityApproval].includes(approvalType) ? "can_approve_note" : "must_approve_note";
        let approvalTypeNote = this.intl.t(APPROVAL_GROUP_SVG_TYPE_BY_ID[approvalGroupTypeId] ? APPROVAL_GROUP_SVG_TYPE_BY_ID[approvalGroupTypeId] : `fs.common.approval.group_types.${approvalType}`);
        return this.intl.t(`fs.common.approval.${approvalNote}`, { approvalType: approvalTypeNote });
    }

    get approvalGroupStatusKey() {
        let statusKey = APPROVAL_KEY_BY_ID[this.args.group.approval_status];
        if (statusKey === 'peer_responded') {
            //  We avoid showing "Peer Responded" in the UI; instead, we will show the chain status.
            statusKey = APPROVAL_KEY_BY_ID[this.args.chain.approval_status];
        }
        return statusKey;
    }

    get approvalGroupStatusLabel() {
        return this.intl.t(APPROVAL_TRANS_PATH_BY_KEY[this.approvalGroupStatusKey]);
    }

    get allowCancelGroupAction() {
        return !this.args.model.archived
            && this.args.hasCancelApprovalPermission();
    }

    get allowEditGroupAction() {
        return !this.args.model.archived
            && this.args.hasEditApprovalGroupPermission;
    }

    get activeGroup() {
        return this.approvalGroupStatusKey === 'requested';
    }

    get hideCreatedBy() {
        return this.args.hideCreatedBy === true;
    }

  get apiUrls() {
		return {
			...API_URLS,
			...(this.args.apiOverrides?.urls || {}),
		};
	}

	get apiParams() {
		return {
			moduleName: pluralize(this.args.moduleName),
			displayId: this.args.model.displayId,
			approvalGroupId: this.args.group.id,
			...(this.args.apiOverrides?.params || {}),
		};
	}

    @action
    showCancelApprovalGroupModal(dropdown) {
        dropdown.actions.close();
        this.showCancelApprovalConfirmation = true;
    }

    @(task(function* () {
        this.showCancelApprovalConfirmation = false;
        let url = buildUrl(this.apiUrls.CANCEL_GROUP, this.apiParams);
        try {
            let resp = yield this.fetch.request(url, {
                method: 'PUT'
            });
            if (resp) {
                this.flashMessages.success(this.intl.t('fs.common.approval.cancel_approval_group_success'));
                this.args.updateApprovalGroupList(resp.approval_chain);
            }
        } catch (error) {
            this.approvalService.handleError(error);
        }
    }).drop()) cancelApprovalGroupAction;
}