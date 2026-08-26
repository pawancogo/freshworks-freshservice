import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { reads } from 'macro-decorators';
import { openUrl } from 'freshservice/utils/common';
import TimeUtil from 'freshservice/utils/time-util';

export default class JourneyRequestSectionComponent extends Component {
  @service intl;
  @service moment;
  @service dateTimeFormats;

  @reads('args.journeyRequest') journeyRequest;
  @reads('args.isLoading') isLoading;

  get initiator() {
    return this.journeyRequest?.requester;
  }

  get initiatorName() {
    return this.initiator?.displayName || this.initiator?.name || '';
  }

  get initiatedOn() {
      const format = this.dateTimeFormats.getFormat['dateTimeWithoutSecsAt'];
      return TimeUtil.formatDate(this.journeyRequest.createdAt, format, this.moment);
  }

  @action
  navigateToJourneyRequest() {
      openUrl('journey-request', this.journeyRequest.displayId, true);
  }
}
