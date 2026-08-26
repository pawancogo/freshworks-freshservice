import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { reads } from "macro-decorators";
import { inject as service } from '@ember/service';
import { getRequestDetailsHeaderOffset } from 'freshservice/utils/modules/journeys/common';
import { action } from '@ember/object';

export default class JourneyLogsComponent extends Component {
  @service intl;
  @service logger;
  @tracked customApiOptions;
  @tracked heightOffset;
  @tracked showActivityDetailsModal;
  @tracked activityIdForDetailsModal;
  @reads ('args.journeyRequestId') journeyRequestId;
  @reads ('args.journeyRequest') journeyRequest;

  constructor() {
    super(...arguments);
    this.initializePage()
  }

	get maxHeightStyle() {
		// Height of header is altered when the journey request is initialised or if the requestedFor is updated
		const changeTriggered = this.journeyRequest?.id || this.journeyRequest?.requestedFor?.id;
		return `height: calc(100vh - ${changeTriggered ? getRequestDetailsHeaderOffset(): 0}px);`;
	}

  initializePage() {
    this.customApiOptions = {
      module: 'journeyService',
      nextPageTokenAttribute: 'start_token',
      requestURL: `journeys/requests/${this.journeyRequestId}/logs`,
      exportURL: `journeys/requests/${this.journeyRequestId}/logs/export`,
      exportToastMessage: this.intl.t('fs.activities.export_success', {displayID: this.journeyRequest.humanDisplayId}),
    };
  }

  @action
  setupEvents() {
    this.heightOffset = getRequestDetailsHeaderOffset();
    document.querySelector('.journey-logs').addEventListener('click', this.openActivityDetailsModal);
  }

  @action
  openActivityDetailsModal(event) {
    const target = event.target.closest('span.activity-info-link');
    if (target) {
      const activityId = target.id.split('activity-id-')[1];
      if (activityId) {
        this.activityIdForDetailsModal = activityId;
        this.showActivityDetailsModal = true;
      } else {
        this.logger.error('Activity ID not found in the target');
      }
    }
  }

  @action
  closeActivityDetailsModal() {
    this.showActivityDetailsModal = false;
    this.activityIdForDetailsModal = null;
  }

  willDestroy() {
    super.willDestroy(...arguments);
    const journeyLogs = document.querySelector('.journey-logs');
    if (journeyLogs) {
      journeyLogs.removeEventListener('click', this.openActivityDetailsModal);
    }
  }
}
