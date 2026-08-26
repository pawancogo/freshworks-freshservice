import { create, isVisible, count } from 'ember-cli-page-object';

export default create({
	predecessorTicketExist : isVisible('[data-test-id="predecessor_tickets"]'),
	successorTicketsExist : isVisible('[data-test-id="successor_tickets"]'),
	predecessorTicketCount: count('[data-test-id="predecessor_tickets"] [data-test-id="ticket-card"]'),
	successorTicketsCount: count('[data-test-id="successor_tickets"] [data-test-id="ticket-card"]'),
	predecessorTicketDelete: isVisible('[data-test-id="predecessor_tickets"] [data-test-id="delete-child-ticket"]'),
	successorTicketsDelete: isVisible('[data-test-id="successor_tickets"] [data-test-id="delete-child-ticket"]')
});
