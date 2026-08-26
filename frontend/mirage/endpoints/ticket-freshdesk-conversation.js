import ticketFreshdeskConversation from 'freshservice/mirage/fixtures/ticket-freshdesk-conversation';

export default function ticketFreshdeskConversationRoutes(server) {
	server.get("/api/_/channel/freshdesk/tickets/:id/freshdesk-conversations", () => {
		return ticketFreshdeskConversation;
	});
}
