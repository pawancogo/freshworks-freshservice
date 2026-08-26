import currencies from 'freshservice/mirage/fixtures/currencies';

export default function currencyRoutes(server) {
	server.get('/api/_/currencies', (/** schema, request */) => ({ currencies }));
}
