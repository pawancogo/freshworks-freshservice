import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { action } from '@ember/object';

export default class ModulesTicketDetailsRelatedTicketsEobTicketsComponent extends Component {
	ticketModel = this.args.ticketModel;

	@tracked shorMoreList = false;

	/**
	 * ticketsList data is utilised for tab based navigation
	 */
	get ticketsList() {
	  return this.config?.ticketsList;
	}

	/**
	 * This getter method returns the list to be displayed
	 * If the shorMoreList is true and has no similar tickets, we show the complete list
	 * Otherwise we will slice the list to 3
	 */
	get displayTicketsList() {
	  const transformedTicketsList = this.config?.transformRelatedTicketsData(this.ticketsList || [])
	  if (this.shorMoreList || !this.hasSimilarTickets) {
	    return transformedTicketsList;
	  }
	  return transformedTicketsList.slice(0, 3);
	}

	get ticketsRemainingCount() {
	  return this.ticketsList.length - this.displayTicketsList.length
	}

	@action
	toggleViewList() {
	  if (this.shorMoreList) window.scrollTo({ top: 1, behavior: 'smooth' });
	  this.shorMoreList = !this.shorMoreList;
	}

	get config() {
	  return this.args.config
	}

	get hasSimilarTickets() {
		return this.args.hasSimilarTickets;
	}
}
