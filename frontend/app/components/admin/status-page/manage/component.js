import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { reads } from 'macro-decorators';
import { TAB_SETTINGS } from 'freshservice/constants/admin/status-page/manage';
import { buildStatusPageBreadcrumbs } from 'freshservice/utils/modules/status-page/common';

export default class StatusPageManage extends Component {
    @tracked tabSettings = TAB_SETTINGS;

    @service router;
    @service currentAccount;
    @service intl;

    @reads('router.currentRoute.name') currentRouteName;
    @tracked activeTabIndex = 0;

    get breadcrumbs() {
        return buildStatusPageBreadcrumbs('MANAGE', this.currentRouteName, this.intl, {
            workspaceId: this.currentAccount.currentWorkspaceId,
            statusPageId: this.args.model.id
        });
    }

    constructor() {
        super(...arguments);
        this.tabSettings = TAB_SETTINGS;
        this.activeTabIndex = this.tabSettings.findIndex(tab => tab.route === this.currentRouteName);
    }

    @action
    onTabChange(tab, oldTab, event) {
        if(event) {
            this.router.transitionTo(this.tabSettings.find(tabObj => tabObj.name === tab)?.route);
        }
    }
}