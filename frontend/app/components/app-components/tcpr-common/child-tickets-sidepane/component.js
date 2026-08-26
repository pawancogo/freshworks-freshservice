import Component from '@glimmer/component';
import { inject as service } from '@ember/service';
import { task } from 'ember-concurrency';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';
import { A } from '@ember/array';
import { reads } from 'macro-decorators';
import { transformRelatedTicketsData } from 'freshservice/utils/ticket-details-util';

export default class ChildTicketsSidepane extends Component {

	@service store;
	@service fetch;
	@service workspaces;
	@service agentsGroups;
	@service router;
	@service currentAccount;
	@service flashMessages;

	@reads('args.childTickets') childTicketList;

	get transformChildTickets() {
		this.childTicketList.forEach(tkt => {
			this.formatTicketData(tkt);
			if (tkt.predecessorTicket && !tkt?.predecessorTicket.isTransformed) {
				let id = tkt.predecessorTicket.display_id;
				// Camelizes the object attributes
				tkt.predecessorTicket = transformRelatedTicketsData([tkt.predecessorTicket], this.agentsGroups)[0];
				tkt.predecessorTicket.id = id;
				this.formatTicketData(tkt.predecessorTicket);
				tkt.predecessorTicket.isTransformed = true
			}
		});

		return A(this.childTicketList);
	}

	/**
	 * This method opens the predecessor ticket accordion and loads the predecessor ticket
	 */
	@action
	togglePredecessor(childTicket) {
		childTicket.set('isOpen', !childTicket.isOpen);
	}

	/**
	 * This method transforms the ticket workspace and responder info
	 */
	formatTicketData(ticket) {
		ticket.workspace = this.workspaces.getWorkspaceObjectById(ticket.workspaceId);
	}

}
