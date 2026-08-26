import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { reads } from "macro-decorators";
import { task } from 'ember-concurrency';
import { JOURNEY_ENTITY_STATUS_MAP } from 'freshservice/constants/module-journeys';

export default class SendReminderComponent extends Component {
  @service fetch;
  @service exceptionHandler;

  @reads('args.journeyRequestId') journeyRequestId;

  constructor() {
    super(...arguments);
    this.initializePage();
  }

  initializePage() {
    this.activityDetails = this.args.activityDetails;
  }

  get disableSendReminder() {
    return this.activityDetails.status !== JOURNEY_ENTITY_STATUS_MAP.in_progress || this.sendReminder.isRunning || this.activityDetails.isReminderSent;
  }

  @(task(function* () {
    try {
      yield this.fetch.request(`journeys/requests/${this.journeyRequestId}/activities/${this.activityDetails.displayId}/reminder`, {
        method: 'POST',
      }, '', 'journey');

      this.activityDetails.set('isReminderSent', true);
    } catch (err) {
      this.exceptionHandler.handleException(err);
    }
  }).drop()) sendReminder;

}
