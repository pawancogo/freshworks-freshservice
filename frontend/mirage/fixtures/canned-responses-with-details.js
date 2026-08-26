export default [
	{
		id: 1,
		folder_id: 1,
		title: 'sample',
		attachments: [],
		content: 'sample content from canned response side modal',
		content_html: '<div>sample content from canned response side modal</div>',
		created_at: '2021-09-13T13:24:14+05:30',
		updated_at: '2021-09-13T13:24:14+05:30'
	},
	{
		id: 2,
		folder_id: 1,
		title: 'sample with attachments',
		attachments: [{
			attachment_url: 'attachment_url',
			content_type: 'application/octet-stream',
			created_at: '2021-09-13T13:24:14+05:30',
			id: 1,
			name: 'attachment_name.png',
			size: 123,
			updated_at: '2021-09-13T13:24:14+05:30'

		}],
		content: 'sample content with attachemnts from canned response side modal',
		content_html: '<div>sample content with attachemnts from canned response side modal</div>',
		created_at: '2021-09-13T13:24:14+05:30',
		updated_at: '2021-09-13T13:24:14+05:30'
	}
];
