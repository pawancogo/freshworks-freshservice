import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

import { API_URLS } from 'freshservice/constants/common/approvals';

export default class EntityDetailsApprovalsShowContentComponent extends Component {
    @service intl;
    @service fetch;
    @service currentAccount;
    @tracked approvalContent;

    constructor() {
        super(...arguments);
        this.loadApprovalContent.perform();
    }

    get approvalsServiceEnabled() {
        return this.currentAccount.hasTempFeature('approvals_writes_to_service');
    }

    @(task(function* () {
        let url = '';
        const contentUrlTemplate = this.args.apiOverrides?.urls?.CONTENT;
        if (contentUrlTemplate) {
            url = this.intl.formatMessage(contentUrlTemplate, { id: this.args.approval.id });
        } else if (this.approvalsServiceEnabled) {
            url = this.intl.formatMessage(API_URLS.NEW_CONTENT, { id: this.args.approval.id });
        } else {
            url = this.intl.formatMessage(API_URLS.CONTENT, {
                module: this.args.modelType,
                item_id: this.args.modelId,
                id: this.args.approval.id
            });
        }
        yield this.fetch.request(url, { method: 'GET' }).then((resp) => {
            if(resp.content) {
                this.approvalContent = resp.content;
            } else {
                this.approvalContent = this.intl.t('fs.tickets.approvals.content_unavailable')
            }
        }).catch(() => {
            this.approvalContent = this.intl.t('fs.tickets.approvals.content_unavailable')
        });
    }).drop()) loadApprovalContent;
}