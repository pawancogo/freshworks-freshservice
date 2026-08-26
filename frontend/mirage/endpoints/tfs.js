import { fetchFieldsResponse, changeFieldStatus } from 'freshservice/mirage/fixtures/tfs';

export default function ticketFieldSuggestionRoutes(server) {
	server.get('/api/_/ticket_field_suggester/fetch_fields', () => {
		return fetchFieldsResponse;
	});

	server.put('/api/_/ticket_field_suggester/change_field_status', () => {
		return changeFieldStatus;
	});

}
