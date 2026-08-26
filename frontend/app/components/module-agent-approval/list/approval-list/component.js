import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { set } from '@ember/object'
import { run } from '@ember/runloop';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
import { loc } from "@ember/string";
import { pluralize } from 'ember-inflector';
import { SORTLISTTYPE, SORTLISTORDER, PRIORITY, URL, APPROVAL_CONFIG_BY_TYPE } from 'freshservice/constants/agent-approvals/approvals';
import { buildUrl } from 'freshservice/utils/common';

const DEFAULT_PER_PAGE = 30;
const APPROVAL_STATUS = {
    'approve': 1,
    'reject': 2
};
export default class ModuleAgentApprovalApprovalListComponent extends Component {
    @service fetch;
    @service currentUser
    @service currentAccount;
    @service flashMessages;
    @service intl;

 
    @tracked orderByValue = this.args.orderBy.name || SORTLISTTYPE[0].name;
    @tracked orderTypeValue = this.args.orderType.name || SORTLISTORDER[0].name;
    @tracked showApprovalDialogIndex;
    @tracked remarks;
    @tracked approvalType;

    queryParams = {
        page: this.args.page || 1, 
        orderBy: this.args.orderBy || SORTLISTTYPE[0],
        orderType: this.args.orderType || SORTLISTORDER[1]
    };
    sortListType = SORTLISTTYPE;
    sortListOrder = SORTLISTORDER;
    perPageRecords =  DEFAULT_PER_PAGE;
    priority = PRIORITY;

    get totalRecords() {
		return this.args.count || 0;
    }

    get notAssumedUser() {
        return !this.currentUser.isAssumedUser;
    }

    get approvalsServiceEnabled() {
        return this.currentAccount.hasTempFeature('approvals_writes_to_service');
    }

    get hasParallelApprovalsFeature() {
        return this.currentAccount.hasTempFeature('parallel_approvals');
    }

    get shouldShowCreatedDetails() {
        return (record) => {
            const config = this.getApprovalConfig(record?.approvable);
            return config?.showCreatedDetails || false;
        };
    }

    getApprovalConfig(approvable) {
        return APPROVAL_CONFIG_BY_TYPE[approvable?.type] || APPROVAL_CONFIG_BY_TYPE.default;
    }

    apiUrls(approvable, id) {
        const baseParams = {
            moduleName: pluralize(approvable?.type),
            displayId: approvable?.display_id,
            id,
        };

        const config = this.getApprovalConfig(approvable);

        return {
            apiParams: {
                ...baseParams,
                ...config.extraParams(approvable)
            },
            apiUrls: config.apiUrls,
            isV2Api: config.isV2Api
        };
    }

    @action
    buildApprovalUrl(approval) {
        const config = this.getApprovalConfig(approval?.approvable);
        return config.approvalURLBuilder(approval);
    }

    @action
    shouldShowMessageSection(approval) {
        const config = this.getApprovalConfig(approval?.approvable);
        return (
            this.currentAccount.publicUrlRestricted &&
            !config.isMessageSectionHidden
        );
    }

    @action 
    setPageNav(page) {
        this.queryParams.page = page;
        this.queryParams.orderBy = this.args.orderBy;
        this.queryParams.orderType = this.args.orderType;
        this.args.setPageNav?.({ page });
        this.args.changeRequest(this.queryParams);
		window.scrollTo(0, 0);    
    }

    closeDropdown(dropdown) {
		run.next(() => {
			dropdown.actions.close();
		});
	}

    @action
    changeOrder(type, val, dropdown){
        if(type === "orderBy") {
            this.orderByValue = val.name
            this.queryParams.orderBy = val;
            this.queryParams.orderType = this.args.orderType;
        } else {
            this.orderTypeValue = val.name;
            this.queryParams.orderType = val;
            this.queryParams.orderBy = this.args.orderBy;
        }
        this.closeDropdown(dropdown);
        this.args.changeRequest(this.queryParams);
    }

    @action
    viewTicketDetail(record) {
        if(record.viewMessage) {
            set(record, "viewMessage", null);
        } else {
            let endpoint = this.approvalsServiceEnabled ? URL.newApprovalContent : URL.approvalContent
            let url = loc(endpoint, [record.id])
            this.fetch.request(url).then(res => {
                set(record, "viewMessage", res);
            }).catch(() =>  {
                this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
            })
        }
    }

    @action
    approveRejectMethod(approvalType, record, index, event) {
        event.stopPropagation();
        this.args.approvalList.forEach(val => {
            this.changeStatus(val);
        });
        record.showRejectActive = approvalType !== "approve";
        record.showApproveActive = approvalType !== "approve";
        set(record, "showApprovalDialogIndex", index);
        set(record, "showHoverCard", true);
        this.approvalType = approvalType;
        this.remarks = "";
    }

    @action
    changeStatus(val) {
        val.showRejectActive = false;
        val.showApproveActive = false;
        set(val, "showApprovalDialogIndex", -1);
        val.showHoverCard = false;
    }

    @action
    textareaChange(event){
        event.stopPropagation();
        return false; 
    }

    @action
    approveRemarks(id, approvable) {
        const { apiUrls, apiParams, isV2Api } = this.apiUrls(approvable, id);
        let url = buildUrl(apiUrls.UPDATE_APPROVAL_URL, apiParams);
        let body = {
            id: id,
            approval_status: APPROVAL_STATUS[this.approvalType],
            remark: this.remarks
        };
        /**
         * For V2 APIs, we should not include the ID in the payload.
         * Hence, we are removing it based on the configuration.
         * PIR approval follows the V2 API request/response pattern.
         */
        if (this.hasParallelApprovalsFeature || isV2Api) {
            url = buildUrl(apiUrls.UPDATE_APPROVAL_MODULE_URL, apiParams);
            body = {
                approval_status: APPROVAL_STATUS[this.approvalType],
                remark: this.remarks
            };
        }
        this.fetch.request(url, { 
            method: 'PUT',
            body
        }).then(() => {
            this.args.changeRequest(this.queryParams, true);
        }).catch(() =>  {
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        })
    }
    @action
    cancelRemarks(record) {
        set(record, "showApprovalDialogIndex", -1);
    }

    @action
    getRemarks(record) {
        if(this.args.tabItem === "historic" && record.remark && record.remark.slice(-1)[0][1]?.length) {
            return record.remark.slice(-1)[0][1];
        }
        return false;
    }

    @action
    getRejectStatus(record) {
        return record.remark && record.remark.slice(-1)[0][0] === 2;
    }  

    @action
    closePopup(record) {
        if(event.target.id !== 'public-approval-remark') {
            set(record, "showHoverCard", false);
            set(record, "showApprovalDialogIndex", -1);
        }
    }

}
