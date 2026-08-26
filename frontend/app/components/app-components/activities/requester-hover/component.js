// This component is cherry pick from the ticket list module. 
// TODO: Need to revisit once the ticket list has been rolled out. 

import Component from '@glimmer/component';
import { action } from '@ember/object';
import { inject as service } from '@ember/service';
export default class RequesterHoverComponent extends Component {

	@service urlFactory;

	get profileLink() {
		let requester = this.args.requester;
		return this.urlFactory.getUserLink(requester?.id, requester?.belongs_to_workspace_ids?.[0], requester?.is_agent);
	}

    @action
	calculatePosition(trigger, content) {
		let { top, left, height, width } = trigger.getBoundingClientRect();
		let contentPosition = content.getBoundingClientRect();
		let triggerClientTop = top + Math.abs(document.body.getBoundingClientRect().top); //get the top of trigger relative to scrolling parent
		let remainingBelowPosition = Math.abs(document.body.scrollHeight - (triggerClientTop + height));
		let style = {
			left: left,
			top: top + 24
		};
		if (this.isRtl && width > contentPosition.width) {
			style.left = left + width - contentPosition.width
		}
		if (remainingBelowPosition < contentPosition.height) {
			style.top = top - contentPosition.height - 10;
		}
		return { style };
	}

    @action
	setDropdownRef(dropdown) {
		this.dropdownElement = dropdown;
	}

    @action
	makeCardFocus() {
		document.querySelector('.requester-card-info').focus();
	}

	@action
	closeDropdown() {
		this.dropdownElement.actions.close();
	}
}