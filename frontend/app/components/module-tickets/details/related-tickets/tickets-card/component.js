import Component from '@glimmer/component';

import { action } from '@ember/object';
import { A } from '@ember/array';
import { tracked } from '@glimmer/tracking';
import { inject as service } from '@ember/service';

export default class ModulesTicketDetailsRelatedTicketsTicketsCardComponent extends Component {
	@service currentUser;
	@service workspaces;
	@service('freddy.addon') freddyAddons;

	@tracked showSimilarIncidentModal = false;
	@tracked currentIncident = null;
	@tracked currentIndex = null;
	
	hasDownvotedInModal = false

	get allowDelete() {
		return this.currentUser.hasScopedAbilities(['edit_ticket_properties'], this.args.ticketModel)
			&& this.args.canDeleteTicket
			&& !this.args.ticketModel.archived;
	}

	get parentPath() {
		return this.args.parentPath || '';
	}

	get childTicketsArray() {
		return A(this.args.childTicketsList);
	}

	@action
	onClickTicketDelete(childTicket) {
		this.args.onClickTicketDelete(childTicket);
	}

	@action
	onTicketSubjectClick(childTicket, index, event) {
		const payload = this.freddyAddons.getTicketMetricsPayload(this.args.ticketModel.id, 'similar_incident_suggester', 'similar_ticket_clicked');
		this.freddyAddons.logMetricsApi.perform({ path: '/similar_incident_suggester/click', payload });
	
		if (this.args.openTicketInModal) {
			event.preventDefault();
			if (this.args.openTicketInModalCallback) {
				this.args.openTicketInModalCallback(childTicket, index);
			} else {
				this.currentIncident = childTicket;
				this.currentIndex = index;
				this.showSimilarIncidentModal = true;
			}
		}
	}

	@action
	onModalDownvote() {
		this.hasDownvotedInModal = true;
	}

	@action
	refreshSimilarListIfDownvoted() {
		if (this.hasDownvotedInModal) {
			this.args.onDownvote();
			this.hasDownvotedInModal = false;
		}
	}
}
