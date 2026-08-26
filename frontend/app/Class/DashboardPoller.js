import { inject as service } from '@ember/service';
import { cancel, debounce } from '@ember/runloop';
import { PlanBasedWidgetInterval } from 'freshservice/constants/dashboard/widget-library';

import DashboardTask from 'freshservice/Class/DashboardTask';

const DEBOUNCE_POLLER = 10000;

export default class DashboardPoller extends DashboardTask {
    @service currentAccount;

    debouncePoller = DEBOUNCE_POLLER;
    browserSwitch = null;
    runDebounce = null;
    reload = null;

    get widgetInterval() {
        let currentPlan = this.currentAccount.subscription.subscription_plan;
        return PlanBasedWidgetInterval(currentPlan);
    }

    afterModel(dashboard) {
        this.startPollingWidgetData(dashboard);
    }

    activate() {
        this.addEventListeners(this.startPollingWidgetData.bind(this));
    }

    deactivate() {
        this.destroy();
    }

    destroy() {
        this.cancelAll();
        this.removeEventListeners();
    }

    cancelAll() {
        this.loadWidgetCategoryData.cancelAll();
        this.getWidgetDataByType.cancelAll();
    }

    addEventListeners(startPollingFn) {
        this.browserSwitch = this.onBrowserTabSwitch.bind(this, startPollingFn);
        this.reload = this.onBrowserReload.bind(this);
        this.pjaxNavigation = this.deactivate.bind(this);

        // Event listener for browser tab switch.
        window.addEventListener('visibilitychange', this.browserSwitch, false);
        // When the browser gets reload, then this event will be triggered.
        window.addEventListener('beforeunload', this.reload, false);
        // After Pjax navigation, this event will be triggered
        document.addEventListener('pjax:end:native', this.pjaxNavigation, false);
    }

    removeEventListeners() {
        window.removeEventListener('visibilitychange', this.browserSwitch, false);
        window.removeEventListener('beforeunload', this.reload, false);
        document.removeEventListener('pjax:end:native', this.pjaxNavigation, false);
    }

    onBrowserReload() {
        this.destroy();
    }

    onBrowserTabSwitch(startPollingFn) {
        // If the browser tab switched periodically, then the poller will triggeres multiple times.
        // So will debounce the poller and it keeps only the latest request.
        cancel(this.runDebounce);

        // Check if the current browser tab gets hidden
        if (document.hidden) {
            // Cancelling only poll items tasks. Initial tasks render should not be stopped when switching tab/window.
            this.cancelAll();
        } else {
            // eslint-disable-next-line
            let runDebounce = debounce(this, () => {
                startPollingFn(); // eslint-disable-line
            }, this.debouncePoller); // Debounced 10 seconds.

            this.runDebounce = runDebounce;
        }
    }
}
