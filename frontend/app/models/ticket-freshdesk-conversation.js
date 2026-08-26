import Model, { attr, belongsTo } from '@ember-data/model';
import { INTEGRATED_RESOURCE_CONVERSATION_SOURCE_MAPPING } from 'freshservice/constants/tickets/conversation';

export default class TicketFreshdeskConversationModel extends Model {
	@attr() requester;
	@attr('string') body;
	@attr('date') updatedAt;
	@attr() attachments;
	@attr('boolean') private;
	@attr('number') source;

	@belongsTo('ticket-freshdesk', { async: false }) ticketId;

	get sourceType() {
		return INTEGRATED_RESOURCE_CONVERSATION_SOURCE_MAPPING[this.source];
	}

	get action() {
		const sourceType = this.sourceType;

		if (sourceType === 'note' && this.private) {
			return "added_private_note";
		} else if (sourceType === 'note' && !this.private) {
			return "added_public_note";
		} else if (sourceType === 'forward_email') {
			return "forwarded"
		} else {
			return "replied"
		}
	}
}
