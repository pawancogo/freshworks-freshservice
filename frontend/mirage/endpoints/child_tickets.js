export default function childTicketsRoutes(server) {
	server.delete('/api/_/tickets/:id/remove_child', () => {
		return "";
	});
}