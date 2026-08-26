/**
 * This file is a wrapper on top of the original analytics collector
 * to provide a simple interface to start and stop the timer to measure
 * the time taken for a specific event.
 * 
 * Eg:
 *    window.RUMMetricsTimer.start('EVENT_NAME');
 *   // do something
 *   window.RUMMetricsTimer.stop('EVENT_NAME');
 * 
 */

(function() {

    window.RUMMetricsTimer = {};
    window.RUMMetricsTimer.start = function(eventName, { shouldPersist, meta } = {}) {
        const isEnabled = !!(window.FW_RUM && window.FW_RUM.isAnalyticsEnabled);

        if(isEnabled) {
            window.FW_RUM.trackEventOnce(eventName, { logName: eventName, shouldPersist, meta }).markStart();
        }
    };

    window.RUMMetricsTimer.stop = function(eventName) {
        const isEnabled = !!(window.FW_RUM && window.FW_RUM.isAnalyticsEnabled);

        if(isEnabled) {
            let event = window.FW_RUM.trackEventOnce(eventName);
            event && event.markEnd().send();
            event && event.remove();
        }
    };
}());