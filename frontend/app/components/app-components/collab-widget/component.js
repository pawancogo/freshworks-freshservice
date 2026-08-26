import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';
import { COLLABORATION, WIDGET_ID_BY_NAME } from 'freshservice/constants/widgets-sidebar/tickets/details';
export default class CollabWidget extends Component {

	@tracked activeTabIndex = this.args.activeTabIndex ?? 0;

	get iconOnlyView() {
		return this.args.collabChannels.length > 2;
	}

	get collabWidgetId() {
		return WIDGET_ID_BY_NAME[COLLABORATION];
	}
}
