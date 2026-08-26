import { TICKET_STATUSES } from 'freshservice/constants/ticket';

const PRIMARY_STATUS = {
	ENABLED: 1,
	DISABLED: 0,
};

const MAX_TEMPLATES_COUNT = 25;

const SAMPLE_RELATED_INCIDENTS = [
	{
		id: 1,
		workspaceId: 2,
		humanDisplayId: '#INC-1',
		subject: 'fs.post_incident_report.templates.form.related_incidents.incident1.subject',
		requester: {
			name: 'Nolan Christopher'
		},
		statusNameText: TICKET_STATUSES[2],
		priority: 4,
		priorityName: 'fs.tickets.priority.urgent'
	},
	{
		id: 2,
		workspaceId: 2,
		humanDisplayId: '#INC-2',
		subject: 'fs.post_incident_report.templates.form.related_incidents.incident2.subject',
		requester: {
			name: 'Nolan Christopher'
		},
		statusNameText: TICKET_STATUSES[2],
		priority: 4,
		priorityName: 'fs.tickets.priority.urgent'
	}
]

export { PRIMARY_STATUS, SAMPLE_RELATED_INCIDENTS, MAX_TEMPLATES_COUNT };
