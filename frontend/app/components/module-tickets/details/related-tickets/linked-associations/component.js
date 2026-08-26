import Component from '@glimmer/component';
import { action } from '@ember/object';

import { LINKED_TICKETS_TAB_COMPONENTS } from 'freshservice/constants/tickets/details';

export default class ModulesTicketDetailsRelatedTicketsLinkedAssociationsComponent extends Component {

	@action
	onClose() {
		this.args.closeModal();
	}

	get tabs() {
		let tabs = [];
		(this.args.associations.relatedTicketsCount) && tabs.push({
			name: 'linked_tickets',
			count: this.args.associations.relatedTicketsCount,
			title: 'fs.tickets.tabs.linked_tickets',
			componentName: LINKED_TICKETS_TAB_COMPONENTS.linked_tickets
		});

		(this.args.associations.problemsCount) && tabs.push({
			name: 'linked_problem',
			count: this.args.associations.problemsCount,
			title: 'fs.tickets.tabs.linked_problem',
			componentName: LINKED_TICKETS_TAB_COMPONENTS.linked_problem
		});
		
		return tabs;
	}

	get defaultTabPosition() {
		return this.tabs.findIndex(t => t.name === this.args.defaultTab);
	}
}
