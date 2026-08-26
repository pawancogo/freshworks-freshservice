export default [
	{
		id: 1,
		description: "<div>Email server 3 has gone down due to a CPU spike</div>",
		description_text: "Email server 3 has gone down due to a CPU spike",
		attachments: [],
		problem_id: 1,
		name: "problem_cause"
	},
	{
		id: 2,
		description: "<div> All employees in the third floor have been affected. They will not be able to send or receive emails until the server is back up</div>",
		description_text: "All employees in the third floor have been affected. They will not be able to send or receive emails until the server is back up",
		attachments: [
			{
				id: 49,
				created_at: '2023-05-19T12:42:05+05:30',
				updated_at: '2023-05-19T12:42:08+05:30',
				name: 'Screenshot 2023-05-11 at 9.41.38 AM.png',
				attachment_url: '',
				content_type: 'image/png',
				size: 89482,
				canonical_url: '',
				canonical_path: '/helpdesk/attachments/49',
				attachable_type: 'Itil::ProblemSymptom',
				parent_id: 1,
			},
		],
		problem_id: 1,
		name: "problem_impact"
	},
	{
		id: 3,
		description: "<div>Email server 3 has gone down due to a CPU spike</div>",
		description_text: "Email server 3 has gone down due to a CPU spike",
		attachments: [],
		problem_id: 1,
		name: "problem_symptom"
	},
]