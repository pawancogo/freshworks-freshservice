import Component from '@glimmer/component';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { reads } from 'macro-decorators';
import { action } from '@ember/object';
import { ERROR_CODES } from 'freshservice/constants/module-journeys';

export default class JourneyDataComponent extends Component {
  @service fetch;
  @service exceptionHandler;
  @reads('args.ticketModel') ticketModel;
  @tracked journeyData;
  @tracked showMore;

  constructor() {
    super(...arguments);
    this.showMore = false;
    this.journeyData = [];
    this.fetchJourneyData.perform();
  }

  get isJourneyDataLoading() {
    return this.fetchJourneyData.isRunning;
  }

  get hideJourneyData() {
    return !this.journeyData?.length && !this.isJourneyDataLoading;
  }

  @(task(function*() {
    try {
      const url = `journeys/requests/activities/journey_data?source=${this.ticketModel.displayId}&type=SERVICE_REQUEST`;
      const microservice = 'journey';
      this.journeyData = yield this.fetch.request(url, '', '', microservice);
    } catch(err) {
      // When the journey request is deleted, the journey data is purged from the database so we don't need to show an error message
      if (err?.error_type !== ERROR_CODES.RESOURCE_NOT_FOUND) {
        this.exceptionHandler.handleException(err);
      }
    }
  }).drop()) fetchJourneyData;

  @action
  showMoreData() {
    this.showMore = !this.showMore;
  }
}