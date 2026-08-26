import Component from '@glimmer/component';

import { action } from '@ember/object';
import { inject as service } from '@ember/service';

export default class UiComponentsDropdownAgentComponent extends Component {
	@service currentUser;

	get currentUserId() {
		return +this.currentUser.userId;
	}

	@action
	onselect(opt){
		this.args.select.actions.choose(opt);
	}

	@action
	mouseEnter(opt){
		this.args.select.actions.highlight(opt);
	}
}