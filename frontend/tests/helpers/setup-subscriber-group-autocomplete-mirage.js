/**
 * Mirage stubs for subscriber-group form external-reference autocompletes.
 * Register per test module — do not add globally in mirage/endpoints/subscriber-group.js
 * (would override /api/_/groups/autocomplete and /api/_/requester_groups/autocomplete for all tests).
 */
export function setupSubscriberGroupAutocompleteMirage(server) {
	server.get('/api/_/requester_groups/autocomplete', (_schema, request) => {
		const q = request.queryParams.q || '';
		const groups = [
			{ id: '1', value: 'Support Team' },
			{ id: '2', value: 'Dev Team' },
			{ id: '3', value: 'Infra Team' },
		].filter(g => g.value.toLowerCase().includes(q.toLowerCase()));
		return { requester_groups: groups };
	});

	server.get('/api/_/groups/autocomplete', (_schema, request) => {
		const q = request.queryParams.q || '';
		const groups = [
			{ id: '1', value: 'IT Agents' },
			{ id: '2', value: 'Ops Agents' },
			{ id: '3', value: 'Support Agents' },
		].filter(g => g.value.toLowerCase().includes(q.toLowerCase()));
		return { groups };
	});
}
