import Route from '@ember/routing/route';
import { action } from '@ember/object';

import { openUrl } from 'freshservice/utils/common';

export default class TicketsPrintRoute extends Route {

	get ticketModel() {
		return this.modelFor('tickets.show');
	}

	model(params, transition) {
		const isInvalidEntity = this.ticketModel.spam || this.ticketModel.deleted || this.ticketModel.archived || this.ticketModel.isSharedWithoutModuleAccess;
		if(isInvalidEntity) {
			const displayId = this.ticketModel.displayId;
			transition.abort();
			openUrl('a/tickets', displayId);
		} else {
			return this.ticketModel;
		}
	}

	//TODO: When Ember ng-progress is implemented without jQuery, the below code can be removed.
	@action
	didTransition() {
		return false;
	}

}
