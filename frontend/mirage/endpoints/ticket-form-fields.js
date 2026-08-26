import ticketFormFields, { suggestedFields } from 'freshservice/mirage/fixtures/ticket-form-fields';
import multiWorkspaceFormFields, { FINANCE_WS_TICKET_FORM_FIELDS, HR_WS_TICKET_FORM_FIELDS }  from 'freshservice/mirage/fixtures/multi-workspace-ticket-form-fields';

export default function ticketFormFieldRoutes(server) {
	server.get('/api/_/ticket_form_fields', () => {
		return {
			ticket_fields: ticketFormFields, // default + custom
			meta: {},
		};
	});

	server.get('/api/_/tickets/:id/field-suggestion', () => {
		return suggestedFields
	});

	server.post('/api/_/ticket_field_suggester/toggle_for_ticket', {});
}

const workspaceTicketFormFieldsRoutes = function(server) {
	server.get('/api/_/ws/:id/ticket_form_fields', (schema, request) => {
		let wsId = request.params.id;

		let fields = multiWorkspaceFormFields;

		if (wsId === '11') {
			fields = FINANCE_WS_TICKET_FORM_FIELDS;
		} else if (wsId === '8') {
			fields = HR_WS_TICKET_FORM_FIELDS;
		}

		return {
			meta: {
				visible_type_field: 'true'
			},
			ticket_fields: fields
		}
	});
}

export { workspaceTicketFormFieldsRoutes };
