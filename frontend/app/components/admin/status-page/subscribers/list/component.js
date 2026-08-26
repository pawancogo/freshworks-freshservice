import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { action } from "@ember/object";
import { A } from '@ember/array';
import { task } from 'ember-concurrency';
import { reads } from 'macro-decorators';
import { getFilterObject } from 'freshservice/utils/common';
import { SIDEBAR_CONTENT, TABS_CONTENT, SUPPORT_URL } from 'freshservice/constants/admin/status-page/subscriber';
import { STATUS_PAGES_ROUTES } from 'freshservice/constants/admin/status-page/common';
import { buildStatusPageBreadcrumbs } from 'freshservice/utils/modules/status-page/common';
export default class StatusPageSubscribersList extends Component {
    perPage = 30;
    page = 1;
    supportUrl = SUPPORT_URL;
    tabsContent = {...TABS_CONTENT};
    sidebar = SIDEBAR_CONTENT;
    @service store;
    @service flashMessages;
    @service intl;
    @service currentAccount;
    @service router;

    @tracked subscribers = A([]);
    @tracked meta = null;
    @tracked filter;
    @tracked orderBy;
    @tracked orderType;
    @tracked isPageLoaded = false;
    @tracked showImportModal = false;
    @tracked showSubscribersLimitReachedInfo = false;
    @tracked currentTab = 'all';

    @reads('args.model') statusPageModel;
    @reads('router.currentRoute.name') currentRouteName;

    get adapterOptions() {
        return {
            statusPageId: this.statusPageModel.id
        }
    }

    get breadcrumbs() {
        return buildStatusPageBreadcrumbs('SUBSCRIBERS', this.currentRouteName, this.intl, {
            workspaceId: this.currentAccount.currentWorkspaceId,
            statusPageId: this.statusPageModel.id
        });
    }

    get newSubscriberRoute() {
        return STATUS_PAGES_ROUTES.SUBSCRIBERS_NEW;
    }

    @task(function* () {
        const queryParams = {
            page: this.page,
            per_page: this.perPage,
            filter: this.filter,
            order_by: this.orderBy,
            order_type: this.orderType
        };
        //Fetching the list of initial list of subscribers.
			const subscribers = yield this.store.query('subscriber', {
				adapterOptions: this.adapterOptions,
				queryParams
			}).catch(() => {
				this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
				return A([]);
			});
        this.subscribers = subscribers?.toArray();

        // We are adding count attribute for meta to make ember table component pagination.
        if(subscribers.meta) {
            this.meta = {
                count: subscribers.meta?.total_count || 0,
                ...subscribers.meta
            };
        }
        if(subscribers.meta?.raw_total_count >= subscribers.meta?.max_limit) {
            this.showSubscribersLimitReachedInfo = true;
        }

        if(!this.isPageLoaded) {
            this.isPageLoaded = true;
        }
    }).drop() loadSubscribers;

    getTabFilterObject(tabName){
        const tabObject = TABS_CONTENT[tabName];
        return tabObject.query ? getFilterObject(...tabObject.query) : undefined;
    }

    @action
    initTask() {
        this.loadSubscribers.perform({page: this.page});
    }

    @action
    onTabChange(tab, oldTab, event) {
        this.currentTab = tab;
        // Initializing filter and page params on tab change. Checking for event object
        // as it is getting triggered twice on render.
        if(event) {
            this.filter = this.getTabFilterObject(tab);
            this.page = 1;
            this.loadSubscribers.perform();
        }
    }

    @action
    toggleSubscriberImportModal(value) {
        this.showImportModal = value;
    }

    @action
    onPageChange({page}) {
        this.page = page;
        this.loadSubscribers.perform();
    }

    @action
    onSort({page, dir, sortBy}){
        this.page = page;
        this.orderBy = sortBy;
        this.orderType = dir;
        this.loadSubscribers.perform();
    }
}
