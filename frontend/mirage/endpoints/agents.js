import { A } from "@ember/array";
import agents from 'freshservice/mirage/fixtures/agents';

export default function agentRoutes(server) {
 	server.get("/search/autocomplete/itil_agents", (schema, request) => {
		const { q } = request.queryParams;
		const filteredAgents = A(agents).filter(agent => agent.email.includes(q.toLowerCase()));

		filteredAgents.forEach((agent) => {
			agent.details = `${agent.value} <${agent.email}>`;
		});
		return { results: filteredAgents };
	});
}
