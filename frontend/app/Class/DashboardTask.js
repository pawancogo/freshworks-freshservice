import Route from '@ember/routing/route';
import { task, timeout } from 'ember-concurrency';
import { inject as service } from '@ember/service';

const MAXCONCURRENCY = 5;

export default class DashboardTask extends Route {
    @service dashboard;
    @service flashMessages;

    getUniqWidgets(widgets) {
        return widgets && widgets.toArray().uniqBy('widgetCategory');
    }

    getAllWidgetsOfType(dashboard = {}, widgetType) {
        return dashboard.widgets.filter(widget => widget.type === widgetType);
    }

    startPollingWidgetData(modalData) {
        let dashboard = modalData || this.controller?.model;
        let uniqWidgets = this.getUniqWidgets(dashboard?.widgets) || [];

        uniqWidgets.forEach((widget) => {
            let refreshInterval = this.widgetInterval[widget.widgetCategory];
            widget.set('refreshInterval', refreshInterval);

            this.loadWidgetCategoryData.perform(widget, dashboard);
        });
    }

    @(task(function* (widget, modalData) {
        this.getWidgetDataByType.perform(widget, modalData);

        // This condition is to prevent the live poll in Edit page.
        if (!(this.notToPollWidgetData || widget.refreshInterval <= 0)) {
            try {
                while (true) {
                    yield timeout(widget.refreshInterval);
                    yield this.getWidgetDataByType.perform(widget, modalData);
                }
            } catch(e) {
                /* eslint-disable no-console */
                console.error(e);
            }
        }
    }).maxConcurrency(MAXCONCURRENCY).enqueue()) loadWidgetCategoryData;

    @(task(function* (widget, dashboard) {
        yield dashboard.getWidgetData({type: widget.widgetCategory})
            .then(widgetResult => {
                this.store.pushPayload({widgets: widgetResult.widgets});
            })
            .catch((error) => {
                if (error.isAdapterError) {
                    // Creating the unauthorized custom error message for Leaderboard, Achievements, Agent availability & Freshvisuals widgets.
                    const widgetPayload = this.getAllWidgetsOfType(dashboard, widget.type).map(widget => {
                        return {
                            id: widget.id,
                            widget_data: { error: "widget_inaccessible" }
                        }
                    });
                    this.store.pushPayload({ widgets: widgetPayload });
                } else {
                    this.flashMessages.danger(this.intl.t('fs.errors.something_went_wrong'));
                }
            })
    }).maxConcurrency(MAXCONCURRENCY).enqueue()) getWidgetDataByType;
}
