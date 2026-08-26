import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { later } from '@ember/runloop'
import { action } from '@ember/object';

export default class UIRuleAttributesEventFieldsComponent extends Component {
	@tracked isContainerFocus = false;

	@action
	onDropDownOpen() {
		this.isContainerFocus = true;
	}

	@action
	onDropDownClose() {
		this.isContainerFocus = false;
	}

	@action
	onContainerFocusIn() {
		this.isContainerFocus = true;
	}

	@action
	onContainerFocusout() {
		later(() => {
			this.isContainerFocus = false;
		}, 0);
	}
}
