import templatesList from 'freshservice/mirage/fixtures/ticket-templates';
import tickets from 'freshservice/mirage/fixtures/tickets';
import { deepCloneNestedObject } from 'freshservice/utils/common';
import { set } from '@ember/object';

export default function ticketTemplates(server) {
	server.get('/api/_/ticket-templates', () => ({
		ticket_templates: templatesList,
		meta: { max_template_count: 0 }
	}));

	server.get('/api/_/ticket-templates/:id', (schema, request) => {
		let ticket = tickets.find(
			(t) => t.subject === 'Test ticket (With all custom fields set)'
		);

		let id = request.params.id;
		if (id === '1') {
      set(ticket, 'workspace_id', 8)
		}

		let ticketTemplates = Object.assign(
			templatesList.find((item) => item.id === request.params.id),
			{
				template_data: ticket
			}
		);

		let ticketTemplatesClone = deepCloneNestedObject(ticketTemplates)
		delete ticketTemplatesClone.template_data.id;
		delete ticketTemplatesClone.template_data.requester;

		return {
			ticket_template: ticketTemplatesClone
		};
	});
}
