import Component from "@glimmer/component";

import { inject as service } from "@ember/service";
import { action } from "@ember/object";
import { equal, reads } from "macro-decorators";

import keyStrokes from "freshservice/constants/keyboard-code-enums";

export default class BulkActionBar extends Component {
	canEditTicketProperties = this.currentUser.hasAbility("edit_ticket_properties");
	canDeleteTicket = this.currentUser.hasAbility("delete_ticket");
	module = this.args.config.moduleCapitalized;
	modulePlural = this.args.config.modulePluralCapitalized;

	@service intl;
	@service currentUser;

	@reads("currentUser.isRtl") isRtl;
	@equal("args.currentFilter", "spam") isSpamFilter;
	@equal("args.currentFilter", "deleted") isTrashFilter;

	horizontalPositionDropdown = this.isRtl? "left" : "right";

	@action
	handleTriggerKey(dropdown, event) {
		//ON-KEY SHIFT + TAB
		if(event.shiftKey && event.keyCode === keyStrokes.TAB) {
			if(event.target.className.includes('bulk-more-trigger') && dropdown.isOpen) {
				dropdown?.actions?.close();
			}
		}	
	}
}
