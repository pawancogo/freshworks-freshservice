import { A } from '@ember/array';

import Response from "ember-cli-mirage/response";
import TICKET_SEARCH_RESPONSE from "freshservice/mirage/fixtures/tickets-search-results";
import SOLUTION_ARTICLE_SEARCH_RESPONSE from 'freshservice/mirage/fixtures/solution-article-search-results';
import agentsGroups from 'freshservice/mirage/fixtures/agents_groups';

export default function searchRoutes(server) {

	server.get("/api/_/search/tickets", (schema, request) => {
		let { query, include } = request.queryParams;
		query = JSON.parse(query);

		// Used in alert-inc association for recent 30 incidents with source as alert
		if (query === "source:14" && include === "requester") {
			let results = TICKET_SEARCH_RESPONSE.results.filter(r => r.source === 14);
			return { results, total: results.length };
		}

		return { results: [], total: 0 };
	});

	server.get("/api/_/search/tickets/filter/display_id", (schema, request) => {
		let { term } = request.queryParams;
		// mock error scenario
		if(term === 'error') return new Response(500, {}, {});
		// mock empty results
		if(term === '2') return { results: [] };
		// mock result for a text term search
		if(term === 'Sample') {
			return { results: A(schema.db.tickets).filter(x => x.subject.includes('Sample')) };
		}
		// mock result if id is 12
		if(term === 12) {
			return { results: [A(schema.tickets).findBy('display_id', +term) ] };
		}
		// mock results
		return { results: TICKET_SEARCH_RESPONSE.results.slice(0, 2) }
	});

	// Used in search for existing incident association with alerts
	server.get("/api/_/search/tickets_global_search", (schema, request) => {
		let { query, search_term, include } = request.queryParams;
		query = JSON.parse(query);
		search_term = JSON.parse(search_term);

		if (query === "source:14" && include === "requester") {
			let results = TICKET_SEARCH_RESPONSE.results.filter(r => r.subject.indexOf(search_term) > -1);
			return results
		}

		return [TICKET_SEARCH_RESPONSE.results[0]];
	});

	server.get('/search/solutions', (/*schema, request*/) => {
		// let { term } = request.queryParams;
		return SOLUTION_ARTICLE_SEARCH_RESPONSE;
	});

	server.get('/search/autocomplete/itil_agents', (schema, request) => {
		let { q, qf } = request.queryParams;
		let filterAgent = schema.db.agents.filter(agent => agent.email.includes(q));
		filterAgent[0][qf] = filterAgent[0]['email']
		return {results: filterAgent};
	});

	server.get('/api/_/search/autocomplete/agents', () => ({
		results: agentsGroups.agents,
	}));
}
