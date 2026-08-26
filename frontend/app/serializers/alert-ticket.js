import ApplicationSerializer from './application';

export default class AlertTicketSerializer extends ApplicationSerializer {
	normalizeFindRecordResponse(store, primaryModelClass, payload /**, id, requestType */) {
		// alertTicket model expects to receive payload in alertTicket key
		payload.alertTicket = { ...payload.ticket };
		delete payload.ticket;
		return super.normalizeFindRecordResponse(...arguments);
	}
}
