import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { reads } from "macro-decorators";
import { SELECT_ALL_PHASE } from 'freshservice/constants/module-journeys';

export default class JourneyProgressComponent extends Component {
  @tracked selectedPhase = SELECT_ALL_PHASE;
  @reads('args.journeyRequestId') journeyRequestId;
  @reads('args.journeyRequest') journeyRequest;

  @action
  setSelectedPhase(phase) {
    this.selectedPhase = phase;
  }
}
