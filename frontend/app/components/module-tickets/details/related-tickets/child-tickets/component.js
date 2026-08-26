import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

import { PARENT_TICKET  } from 'freshservice/constants/tickets/details';

export default class ModulesTicketDetailsRelatedTicketsChildTicketsComponent extends Component {
	@tracked shorMoreList = false;
	@tracked totalTicketsCount = this.config.totalTicketsCount;
	PARENT_TICKET = PARENT_TICKET;

	/**
	 * This getter method returns the list to be displayed
	 * If the shorMoreList is true and has no similar tickets, we show the complete list
	 * Otherwise we will slice the list to 3
	 */
	get displayticketsList() {
		if (this.shorMoreList || !this.hasSimilarTickets) {
			return this.config.ticketsList;
		}
		return this.config.ticketsList.slice(0, 3);
	}

	get ticketsRemainingCount() {
		return this.totalTicketsCount - this.displayticketsList.length
	}

	get hasSimilarTickets() {
		return this.args.hasSimilarTickets;
	}

	get config() {
		return this.args.config
	}

	@action
	loadMoreList() {
		this.shorMoreList = true;
		this.config.loadMoreTickets();
	}

	@action
	hideMoreList() {
		this.shorMoreList = false;
		window.scrollTo({ top: 1, behavior: 'smooth' });
	}

	@action
	updateTabCount() {
		if (this.args.ticketType === 'child_ticket') {
			this.args.updateTabCount(this.args.triggerchildTicketsCountChange, 'child_ticket');
			this.totalTicketsCount += this.args.triggerchildTicketsCountChange;
		}
	}
}
