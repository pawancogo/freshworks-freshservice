import Component from '@glimmer/component';
import { reads } from "macro-decorators";

export default class JourneyWidgetsComponent extends Component {
  @reads('args.journeyRequest') journeyRequest;
  @reads('args.journeyRequest.requester') requester;
  @reads('args.journeyRequest.requestedFor') requestedFor;
}