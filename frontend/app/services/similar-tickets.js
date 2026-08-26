import { inject as service } from '@ember/service';
import Service from '@ember/service';

export default class SimilarTicketsService extends Service {
	@service store;
	@service intl;

	_similarTicketSuggestionsResponse;

	async getSimilarTicketSuggestions(ticketModel, cachedResponse = false) {
		if (cachedResponse && this._similarTicketSuggestionsResponse) {
			return this._similarTicketSuggestionsResponse;
		}
		try {
			const response = await ticketModel.similarIncidents();
			this._similarTicketSuggestionsResponse = response.similar_ticket_suggestions;
			return this._similarTicketSuggestionsResponse;
		} catch (err) {
			throw (this.intl.t('fs.errors.something_went_wrong'))
		}
	}

	async getSimilarTicketDetails(ticketModel, payload = {}) {
		try {
			const similarTicketDetailsRes = await ticketModel.similarIncidentsInfo(payload);
			this.store.pushPayload({'tickets': similarTicketDetailsRes});
			return similarTicketDetailsRes;
		} catch (err) {
			throw (this.intl.t('fs.errors.something_went_wrong'))
		}
	}

	resetServiceState() {
		this._similarTicketSuggestionsResponse = null;
	}
}
