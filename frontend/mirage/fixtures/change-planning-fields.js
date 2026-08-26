export default [
	{
		id: 1,
		description: '<div>hey world</div>',
		description_text: 'hey world',
		attachments: [
			{
				attachable_type: 'Itil::ChangeReason',
				attachment_url: '',
				content_type: 'image/png',
				created_at: '2023-10-12T17:50:04+05:30',
				id: 66,
				name: 'Screenshot 2023-10-10 at 3.59.03 PM.png',
				parent_id: 1,
				size: 185898,
				updated_at: '2023-10-12T17:50:54+05:30'
			}
		],
		change_id: 1,
		name: 'change_reason'
	},
	{
		id: 2,
		description: '<div>fdsfdssdf</div>',
		description_text: 'fdsfdssdf',
		attachments: [],
		change_id: 1,
		name: 'change_impact'
	},
	{
		id: 3,
		description: '<div>1.Backup existing information from the old server<br>2.Setup the new server with Windows Server 2008<br>3.Install Exchange Server and configure it<br>4.Import data from the backup and get the server up and running.</div><div>fsdfdsf</div>',
		description_text: '1.Backup existing information from the old server 2.Setup the new server with Windows Server 2008 3.Install Exchange Server and configure it 4.Import data from the backup and get the server up and running.  fsdfdsf',
		attachments: [],
		change_id: 1,
		name: 'change_plan'
	},
	{
		id: 4,
		description: '<div>with attachments</div>',
		description_text: 'with attachments',
		attachments: [
			{
				attachable_type: 'Itil::BackoutPlan',
				attachment_url: '',
				content_type: 'image/png',
				created_at: '2023-10-10T16:00:48+05:30',
				id: 63,
				name: 'Screenshot 2023-10-10 at 3.59.03 PM.png',
				parent_id: 4,
				size: 185898,
				updated_at: '2023-10-10T16:01:02+05:30'
			}
		],
		change_id: 1,
		name: 'backout_plan'
	},
	{
		id: 5,
		description: '<div>Test field description</div>',
		description_text: 'Test field description',
		change_id: 1,
		name: 'cfp_custom_plan_i'
	},
	{
		id: 6,
		description: '<div><img src="/a/assets/images/app-common/freddy.svg">Test field</div>',
		description_text: 'Test field',
		attachments: [],
		change_id: 1,
		name: 'cfp_custom_plan_ii'
	}
]
