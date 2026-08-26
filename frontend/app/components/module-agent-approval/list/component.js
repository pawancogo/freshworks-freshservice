import Component from '@glimmer/component';
import { tracked } from "@glimmer/tracking";
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { action, set } from '@ember/object';
import { loc } from "@ember/string";
import { APPROVALS, SORTLISTTYPE, SORTLISTORDER, URL } from 'freshservice/constants/agent-approvals/approvals';

class QueryParams {
    @tracked page;
    @tracked orderBy;
    @tracked orderType;
    constructor(page,orderBy, orderType) {
      this.page = page;
      this.orderBy = orderBy;
      this.orderType = orderType;
    }
  }
  
export default class ModuleAgentApprovalApprovalComponent extends Component {
    @service fetch;
    @service flashMessages;
    @service intl;
    @service router;
    @service currentAccount;

    @tracked approvalList;
    @tracked approvalView ="pending";
    @tracked approvalFilter="all";
    @tracked count;
    @tracked isLoading = true;
    @tracked getCount = true;
    @tracked queryParams = new QueryParams(1, SORTLISTTYPE[0], SORTLISTORDER[1]);
    @tracked approvalTitle = APPROVALS[0].name;

    get sidePaneList() {
        return APPROVALS;
    }

    get approvalsServiceEnabled() {
        return this.currentAccount.hasTempFeature('approvals_writes_to_service');
    }

    constructor() {
        super(...arguments);
        if(this.router.location?.concreteImplementation?.location.hash === "#historical_approvals") {
            this.approvalView = "historic";
        }
        this.fetchApprovalList.perform();
    }

    @action
    childChangeRequest(params, count = false) {
        this.isLoading = true;
        this.queryParams = params;
        this.getCount = count;
        this.fetchApprovalList.perform();
    }

    @action
    changeRequestType(approvalFilter) {
        this.isLoading = true;
        this.approvalTitle = approvalFilter.name;
        this.approvalFilter = approvalFilter.value;
        this.getCount = true;
        this.fetchApprovalList.perform();
    }
    @action
    onTabChange(tab) {
        let tabItem = tab === "pending_approvals" ? "pending": "historic";
        this.isLoading = true;
        this.getCount = true;
        this.approvalView = tabItem;
        //using set method - throws error when tab changes after pagination clicks
        set(this.queryParams, "page", 1)
        this.fetchApprovalList.perform();
    }

    @(task(function* () {
        let url = this.approvalsServiceEnabled ? URL.newApprovalList : URL.approvalList
        let fetchApprovals  = loc(url, [this.approvalView, this.queryParams.orderBy.value, this.approvalFilter, this.queryParams.orderType.value, this.queryParams.page, this.getCount])
		yield this.fetch.request(fetchApprovals).then(res => {
            this.isLoading = false;
            this.approvalList = res.approvals;
            if(this.getCount) {
                this.count = res.meta.count;
                this.getCount = false;
            }
            window.scrollTo(0,0)
        }).catch(() =>  {
            this.isLoading = false;
            this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
        });
    }).drop()) fetchApprovalList;

}
