export default function rtsRoutes(server) {

  //RTS related test doesn't exist as of now
  //Creating a dummy route to avoid errors in other test cases
	server.get('/api/_/rts', () => {
		return { rts: { cdn_url: '/assets/external-js/rts-test.js' } };
	});
}
