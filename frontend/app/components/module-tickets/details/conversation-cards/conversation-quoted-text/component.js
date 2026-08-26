import Component from '@glimmer/component';

import { inject as service } from '@ember/service';
import { action } from '@ember/object';
import { tracked } from '@glimmer/tracking';

export default class ModuleTicketsDetailsConversationCardsConversationQuotedTextComponent extends Component {
	@service intl;

	@tracked showQuotedText = false;

	get showHideQuotedTextLabel(){
		return this.intl.t(this.showQuotedText ? 'fs.tickets.conversations.hide_quoted_text' : 'fs.tickets.conversations.show_quoted_text');
	}

	@action
	toggleQuotedTextView() {
		this.showQuotedText = !this.showQuotedText;
	}
}
