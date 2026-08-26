import Component from "@glimmer/component";
import { action } from '@ember/object';
export default class OverviewListDisplayWidgetComponent extends Component {

	@action
	handleMouseOver(event) {
		if(this.args.isDisabled){
			this.triggerEvent = event;
		}
	}
}
