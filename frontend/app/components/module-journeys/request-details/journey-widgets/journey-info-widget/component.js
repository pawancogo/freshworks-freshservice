import Component from '@glimmer/component';
import { reads } from "macro-decorators";
import { inject as service } from '@ember/service';
import TimeUtil from 'freshservice/utils/time-util';

export default class JourneyInfoWidgetComponent extends Component {
  @service moment;
  @service dateTimeFormats;
  @service workspaces;
  @reads ('args.journeyRequest') journeyRequest;

  get workspaceModelData() {
    return this.workspaces.getWorkspaceObjectById(this.journeyRequest.workspaceId);
  }

  get createdAt() {
    return this.timeFormat(this.journeyRequest?.createdAt);
  }

  timeFormat(value) {
		let format = this.dateTimeFormats.getFormat['dateTimeWithoutSecsAt'];
		return TimeUtil.formatDate(value, format, this.moment);
	}
}