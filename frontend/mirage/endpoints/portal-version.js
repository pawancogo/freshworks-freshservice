import PORTAL_VERSION from "freshservice/mirage/fixtures/portal-version";


export default function supportPortalRoutes(server) {

	server.get('/api/_/portal-versions/draft', () => {
		return  {
				"portal_version": PORTAL_VERSION,
				}
	})
}
