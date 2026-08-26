import ApplicationSerializer from "./application";

export default class TicketFreshdeskSerializer extends ApplicationSerializer {
	normalizeResponse(store, modelClass, payload, id, requestType) {
		payload['ticket_freshdesk'] = payload.freshdesk_ticket;
		delete payload.freshdesk_ticket;

		return super.normalizeResponse(store, modelClass, payload, id, requestType);
	}
}
