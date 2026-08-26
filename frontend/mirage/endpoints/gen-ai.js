import Response from 'ember-cli-mirage/response';

const ERRORS = {
	server_error: {
		errors: 'Internal Server Error',
	},
};

export default function genAiRoutes(server) {
	server.post('/api/_/gen-ai/expand-text', () => {
		if (server.internalServerError) {
			return new Response(500, {}, ERRORS.server_error);
		}
		return { success: true };
	});
}
