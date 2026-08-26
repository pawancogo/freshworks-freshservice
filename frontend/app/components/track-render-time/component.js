import Component from '@glimmer/component';
import { scheduleOnce } from '@ember/runloop';

export default class TrackRenderTime extends Component{
  constructor() {

    super(...arguments);

    if(this.nameForTrackingRenderTime) {
      if(window.RUMMetricsTimer) {
        let trackingId = this.nameForTrackingRenderTime + '_render_time';

        let eventName = 'COMP_PAINT_#' + trackingId;
        window.RUMMetricsTimer.start(eventName)

        scheduleOnce('afterRender', this, markEnd(eventName));
      }
    }

    function markEnd(eventName) {
      return () => {
        window.RUMMetricsTimer.stop(eventName);
      };
    }
  }
}
