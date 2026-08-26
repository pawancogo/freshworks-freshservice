import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';

const rootKey = 'fs.journeys.journey_requests.auto_refresh';

export default class ModuleJourneysListAutoRefreshComponent extends Component {
  @service intl;
  @service('sockets.journey-requests-list-rts') rtsInstance;
	@service fetch;
	@service store;

  get showAutoRefreshNotification() {
		return this.rtsInstance.isPillVisible && this.requestUpdates.length > 0;
	}

	/**
	 * Returns the updates that are triggered by different actors
	 */
	get requestUpdates() {
		return this.rtsInstance.requestStatusUpdates.filter(update => update.isDifferentActor);
	}

  get notificationInfoText() {
    if (this.requestUpdates?.length > 0) {
			return this.intl.t(`${rootKey}.request_update`, { count: this.requestUpdates?.length })
		}
    return '';
  }

	destroyRTS() {
		this.rtsInstance.closeRTSConnection();
	}

  @action
  hideNotification() {
		this.rtsInstance.isPillVisible = false;
	}

  @action
  onAutoRefreshReload() {
    this.args?.onAutoRefreshReload();
  }

	willDestroy() {
		super.willDestroy(...arguments);
		this.destroyRTS();
	}
}
