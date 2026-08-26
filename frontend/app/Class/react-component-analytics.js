import { action } from '@ember/object';
import { underscore } from '@ember/string';
import { LIFECYCLE_EVENTS } from 'freshservice/constants/react/render-component-map';

export default class ReactComponentAnalytics {
  // This event is used to track the time React taking to load the common assets (remoteEntry.ts, renderComponent.ts, react, react-dom, etc). By this time React is ready to mount the component.
  // This will not include the time taken to load the component and component specific assets.
  // React assets time and React is initialized
  reactAssetsLoadedEventName = 'react_rc_boot_time';

  constructor(componentName, trackComponentRenderTime = true) {
    this.componentName = componentName;
    this.isTrackingEnabled = window.RUMMetricsTimer && trackComponentRenderTime;
  }

  // This event is used to track the time taken to load the component and component specific assets including the time taken to load the common assets.
  // This will be triggered when the component is mounted.
  // This will not include the time taken to completely load the component resolving api calls, etc.
  // react assets + component specific assets time
  get reactComponentMountedEventName() {
    return `react_rc_mounted_COMP_PAINT_#${underscore(this.componentName)}`;
  }

  // This is used to track the time taken to load the component time which includes the time taken to load the common assets and component specific assets and api calls.
  // This will be triggered when the component is completely loaded.
  get reactComponentFullyLoadedEventName() {
    return `react_rc_fully_loaded_COMP_PAINT_#${underscore(this.componentName)}`;
  }

  @action
  initAnalyticsTracking() {
    if (this.isTrackingEnabled) {
      this.sendAnalyticsEvent(this.reactAssetsLoadedEventName, true);
      this.sendAnalyticsEvent(this.reactComponentMountedEventName, true);
      this.sendAnalyticsEvent(this.reactComponentFullyLoadedEventName, true);
    }
    
  }

  @action
  trackMetrics(action) {
    switch (action) {
      case LIFECYCLE_EVENTS.init:
        this.sendAnalyticsEvent(this.reactAssetsLoadedEventName, false);
        break;
      case LIFECYCLE_EVENTS.componentMounted:
        this.sendAnalyticsEvent(this.reactComponentMountedEventName, false);
        break;
      case LIFECYCLE_EVENTS.componentFullyLoaded:
        this.sendAnalyticsEvent(this.reactComponentFullyLoadedEventName, false);
        break;
    }
  }

  /**
   * This method is used to send the analytics event to the RUM.
   * @param {string} eventName - The name of the event to be sent.
   * @param {boolean} start - Whether to start or stop the timer for the event.
   * @param {boolean} shouldPersist - Whether to persist the event or not. if persist is true, the event will be persisted and will be sent to haystack only once for the first time.
   */
  @action
  sendAnalyticsEvent(eventName, start = true, shouldPersist = true) {
    if (this.isTrackingEnabled) {
      let { firstTransition } = window.FW_RUM_EMBER_ADAPTER;
      const meta = {
        'firstTransition': firstTransition,
      }
      start
        ? window.RUMMetricsTimer.start(eventName, { shouldPersist: shouldPersist, meta })
        : window.RUMMetricsTimer.stop(eventName);
    }
  }
}