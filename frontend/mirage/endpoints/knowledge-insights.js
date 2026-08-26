import Response from "ember-cli-mirage/response";
import SOLUTION_ARTICLES from "freshservice/mirage/fixtures/solution-articles";

export default function KnowledgeInsightsRoute(server) {
	server.get('/api/_/solutions/kbase_insights/cues/assigned', (schema) => {
		return new Response(200, {}, { assigned_cues: schema.db.assignedCues, refresh_date: new Date() });
	});

	server.get('api/_/solutions/kbase_insights/cues/suggested', (schema) => {
		return new Response(200, {}, { suggested_cues: schema.db.suggestedCues, refresh_date: new Date(), meta_information: { total_items: 5 } });
	});

	server.get('/api/_/solutions/kbase_insights/cues/26790', (schema) => {
		return new Response(200, {}, { knowledge_cue: schema.db.cueDetails[0] });
	});

	server.get('/api/_/solutions/kbase_insights/cues/search_articles', () => {
		return new Response(200, {}, { search_results: SOLUTION_ARTICLES });
	});

	server.post('/api/_/solutions/kbase_insights/cues/undefined/feedback', () => {
		return new Response(200, {}, {})
	});
}
