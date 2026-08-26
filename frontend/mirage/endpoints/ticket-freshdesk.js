import ticketFreshdesk from 'freshservice/mirage/fixtures/ticket-freshdesk';

export default function ticketFreshdeskRoutes(server) {
	server.get("/api/_/channel/freshdesk/tickets/:id/ticket_freshdesk", () => {
        return ticketFreshdesk;
    });
}
