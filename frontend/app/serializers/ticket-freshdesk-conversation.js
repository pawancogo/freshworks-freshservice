import ApplicationSerializer from "./application";

export default class TicketFreshdeskConversationSerializer extends ApplicationSerializer {
	normalizeResponse(store, modelClass, payload, id, requestType) {
		payload['ticket_freshdesk_conversation'] = payload.freshdesk_ticket_conversations;
		delete payload.freshdesk_ticket_conversations;

		return super.normalizeResponse(store, modelClass, payload, id, requestType);
	}
}
