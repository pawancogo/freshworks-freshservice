import { A } from "@ember/array";

const DEFAULT_PER_PAGE = 30;

export default function conversationsRoutes(server) {

	server.get("/api/_/tickets/:id/conversations", (schema, request) => {
		let ticketId = +request.params.id;

		let conversations = ticketId === 22 ? A(schema.db.conversations) : A(schema.db.conversations).filterBy('ticket_id', +ticketId);
		let totalConvCount = conversations.length;

		let per_page = +request.queryParams.per_page || DEFAULT_PER_PAGE;
		let offset = +request.queryParams.offset;
		let from, to;

		if(offset){
			from = offset || 0;
			to = from + per_page;
		}else{
			let pageNo = request.queryParams.page || 1;

			from = per_page * (pageNo-1);
			to = per_page * (pageNo);
		}

		conversations = conversations.slice(from, to);

		return {
			conversations: conversations,
			meta: {
				count: totalConvCount
			}
		};
	});

	server.get("/api/_/tickets/:id/outgoing-email-failures", (schema) => {
		let outgoingEmailFailures = schema.db.outgoingEmailFailures.map(item => {
			delete item.id;
			return item
		});
		return {
			"email_failure_details": outgoingEmailFailures
		};
	})

	server.get("/search/autocomplete/users_and_agent_groups", (schema) => {
		const users = schema.db.agents.map(i => ({
			...i,
			value: i.name,
			details: `${i.name} <${i.email}>`
		}))

		let groups = schema.db.groups.map(item => ({
			id: item.id,
			name: item.name,
			value: item.name,
			agent_count: item.agent_count,
		}));

		return {
			users,
			agent_groups: groups,
		};
	})

}
