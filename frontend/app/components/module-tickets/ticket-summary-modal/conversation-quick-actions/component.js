import Component from '@glimmer/component';

import { action } from '@ember/object';
import { openUrl } from 'freshservice/utils/common';

import { inject as service } from '@ember/service';

export default class ModuleTicketsDetailsConversationActionsComponent extends Component {
	@service currentUser;
	@service store;
	@service router;

	@action
	openTicketWithAction(type){
		const url = this.router.urlFor('tickets.show.index', this.args.ticketModel.displayId, {
			queryParams: { editor: type }
		})
		openUrl(url, null, true);
	}

	get currentAgent() {
		return this.store.peekRecord('agent', this.currentUser.userId);
	}
}
