
export default function uploadImage(server) {

	server.post('/api/_/inline_images', () => {
		return  {
			'link': '/assets/portal_v2/hero-left.svg',
			"fileid": '1'
		}
	})
}