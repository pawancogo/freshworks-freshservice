import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from "@ember/object";

import {
    FRESHVISUAL_TIMER_RESET,
    FRESHVISUAL_DEFAULT_INTERVAL,
    FRESHVISUAL_TIMER_TEXT_UPDATE_INTERVAL
} from 'freshservice/constants/dashboard/freshvisuals';

export default class WidgetFreshvisualsComponent extends Component {
    freshvisualTimer = null;
    @tracked showModal = false;
    slaTableModel = null;
    @tracked freshvisualRefreshInterval = FRESHVISUAL_TIMER_RESET;

    constructor() {
        super(...arguments);

        if(!this.args.isEdit) {
            this.updateFreshvisualRefreshInterval();

            // Event listener for browser tab switch.
		    window.addEventListener('visibilitychange', this.onBrowserTabSwitch.bind(this), false);
        }
    }

    // Updating refresh interval for freshvisuals to show countdown of time left till next auto refresh
    updateFreshvisualRefreshInterval() {
        this.freshvisualTimer = setInterval(() => {
            if (this.freshvisualRefreshInterval >= FRESHVISUAL_DEFAULT_INTERVAL) {
                // This condition should be removed after polling is implemneted for fetching widget data
                // Temporarily adding this to avoid negative value in 'freshvisualRefreshInterval' countdown
                this.freshvisualRefreshInterval = FRESHVISUAL_TIMER_RESET;
            } else {
                this.freshvisualRefreshInterval++;
            }
        }, FRESHVISUAL_TIMER_TEXT_UPDATE_INTERVAL);
    }

    onBrowserTabSwitch() {
        // Check if the current browser tab gets hidden
        if (document.hidden) {
            this.clearActiveInterval();
        }
    }

    clearActiveInterval() {
        clearInterval(this.freshvisualTimer);

        this.freshvisualTimer = null;
        this.freshvisualRefreshInterval = FRESHVISUAL_TIMER_RESET;
    }

    willDestroy() {
        super.willDestroy(...arguments);

        this.clearActiveInterval();
        window.removeEventListener('visibilitychange', this.onBrowserTabSwitch.bind(this), false);
    }

    @action
    didUpdateContent() {
        if(!this.args.isEdit) {
            this.clearActiveInterval();
            this.updateFreshvisualRefreshInterval();
        }
    }

    @action
    showTable(currentDashboard) {
        currentDashboard.getWidgetData({type: this.args.widget.widgetCategory, view: 'table'})
            .then(widgetResult => {
                this.showModal = true;
                this.slaTableModel = widgetResult.widgets.filter((widget) => {
                    return widget.id == this.args.widget.id;
                });
                this.slaTableModel = this.slaTableModel[0];
            });
    }
}
