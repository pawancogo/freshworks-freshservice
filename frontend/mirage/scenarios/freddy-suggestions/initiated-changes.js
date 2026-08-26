import changes from 'freshservice/mirage/constants/freddy-suggestions/changes';

export default function (server) {
    const firstObject = Object.keys(changes)[0];
	const changeIds = changes[firstObject]?.initiating_changes?.closed;
	changeIds?.forEach((id) => server.create('change', {
		id,
		associated_problem_count: 1,
		associated_incident_count: 2 
	}));
	const ticketIds = [1, 2];
	ticketIds.forEach(ticketId => {
		server.create('ticket', {
			id: ticketId,
			subject: `Test ${ticketId}` ,
			human_display_id: `INC-${ticketId}`,
			workspace_id: 2,
			assoc_change_id: 4,
			status: 1,
			status_name: 'Open',
			priority: 1,
			priority_name: 'Low'
		});
	});
	server.create('problem', {
		id:1,
		subject: 'Test',
		human_display_id: 'PRB-1',
		workspace_id: 2,
		assoc_change_id: 4,
		status: 1,
		status_name: 'Open',
		priority: 1,
		priority_name: 'Low'
	});
}