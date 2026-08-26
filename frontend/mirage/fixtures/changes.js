export default [
	{
		id: 1,
		human_display_id: 'CHN-1',
		subject: 'Upgrade Web Server',
		status: 1,
		display_id: 1,
		status_name: 'Open',
		priority: 1,
		priority_name: 'Low',
		requester_id: 2,
		description: '<div>Hi guys, <br/><br/>We have been facing issues when we try to reach Email Server 3. Looks like there is something wrong here.<br/><br/>Regards<br/> Rachel<br/> </div> ',
		agent_id: null,
		group_id: null,
		impact: 1,
		risk: 1,
		change_type: 1,
		planned_start_date: null,
		planned_end_date: null,
		department_id: null,
		category: null,
		sub_category: null,
		item_category: null,
		description_text: 'fds fsd fsd',
		approval_status: 4,
		change_window_id: null,
		created_at: '2022-09-27T07:40:03-04:00',
		updated_at: '2022-09-27T07:40:03-04:00',
		blackout_window: {},
		state_traversal: [],
		assets: [
			{
				id: 1,
				created_at: '2022-08-10T14:07:25-04:00',
				updated_at: '2022-08-10T14:07:25-04:00',
				display_id: 2,
				name: 'Dell Monitor',
				impact: {
					id: 1,
					name: 'low'
				},
				user: {}
			},
			{
				id: 2,
				created_at: '2022-08-10T14:07:25-04:00',
				updated_at: '2022-08-10T14:07:25-04:00',
				display_id: 3,
				name: 'Logitech Mouse',
				impact: {
					id: 1,
					name: 'low'
				},
				user: {}
			}
		],
		custom_fields: {
			custom_date: null,
			untitled: false
		},
		planning_fields: {
			custom_fields: {}
		},
		is_editable: true
	},
	{
		id: 2,
		human_display_id: 'CHN-2',
		subject: 'Change Template With PlanningFields',
		status: 1,
		display_id: 2,
		status_name: 'Open',
		priority: 1,
		priority_name: 'Low',
		requester_id: 2,
		description: '<div>Hi guys, <br/><br/>We have been facing issues when we try to reach Email Server 3. Looks like there is something wrong here.<br/><br/>Regards<br/> Rachel<br/> </div> ',
		agent_id: null,
		group_id: null,
		impact: 1,
		risk: 1,
		change_type: 1,
		planned_start_date: null,
		planned_end_date: null,
		department_id: null,
		category: null,
		sub_category: null,
		item_category: null,
		description_text: 'fds fsd fsd',
		approval_status: 4,
		change_window_id: null,
		created_at: '2022-09-27T07:40:03-04:00',
		updated_at: '2022-09-27T07:40:03-04:00',
		blackout_window: {},
		attachments: [
			{
				id: 1,
				content_type: 'text/csv',
				size: 288,
				name: 'samsung_note_7_list.csv',
				attachment_url: '',
				created_at: '2021-04-04T08:00:20Z',
				updated_at: '2021-04-04T08:00:20Z',
			},
		],
		assets: [
			{
				id: 1,
				created_at: '2022-08-10T14:07:25-04:00',
				updated_at: '2022-08-10T14:07:25-04:00',
				display_id: 2,
				name: 'Dell Monitor',
				impact: {
					id: 1,
					name: 'low'
				},
				user: {}
			},
			{
				id: 2,
				created_at: '2022-08-10T14:07:25-04:00',
				updated_at: '2022-08-10T14:07:25-04:00',
				display_id: 3,
				name: 'Logitech Mouse',
				impact: {
					id: 1,
					name: 'low'
				},
				user: {}
			}
		],
		custom_fields: {
			custom_date: null,
			untitled: false
		},
		planning_fields: {
			backout_plan: {
				description: 'backout plan',
				attachments: []
			},
			change_impact: {
				description: 'change impact',
				attachments: []
			},
			change_plan: {
				description: 'change plan',
				attachments: [
					{
						attachment_url: '',
						canonical_url: '',
						content_type: 'image/png',
						created_at: '2023-10-04T09:24:17-04:00',
						id: 1,
						name: 'Image.png',
						size: 56034,
						updated_at: '2023-10-04T09:24:28-04:00'
					}
				]
			},
			change_reason: {
				description: 'change reason',
				attachments: []
			},
			custom_fields: {
				cfp_custom_planning_field_1: {
					description: 'Global Custom planning field 1',
					attachments: [
						{
							attachment_url: '',
							canonical_url: '',
							content_type: 'image/png',
							created_at: '2023-10-04T09:24:17-04:00',
							id: 2,
							name: 'Image.png',
							size: 56034,
							updated_at: '2023-10-04T09:24:28-04:00'
						}
					]
				},
				cfp_custom_planning_field_2: {
					description: 'Global Custom planning field 2',
					attachments: [
						{
							attachment_url: '',
							canonical_url: '',
							content_type: 'image/png',
							created_at: '2023-10-04T09:24:17-04:00',
							id: 2,
							name: 'Image.png',
							size: 56034,
							updated_at: '2023-10-04T09:24:28-04:00'
						}
					]
				}
			}
		},
		is_editable: true,
		workspace_id: 23
	},
	{
		id: 3,
		human_display_id: 'CHN-3',
		subject: 'Upgrade Email Server',
		status: 1,
		display_id: 3,
		status_name: 'Open',
		priority: 1,
		priority_name: 'Low',
		requester_id: 2,
		description: '<div>Hi guys, <br/><br/>We have been facing issues when we try to reach Email Server 3. Looks like there is something wrong here.<br/><br/>Regards<br/> Rachel<br/> </div> ',
		agent_id: null,
		group_id: null,
		impact: 1,
		risk: 1,
		change_type: 1,
		planned_start_date: '2022-09-27T07:40:03-04:00',
		planned_end_date: '2022-09-28T07:40:03-04:00',
		department_id: null,
		category: null,
		sub_category: null,
		item_category: null,
		description_text: 'fds fsd fsd',
		approval_status: 4,
		change_window_id: null,
		created_at: '2022-09-27T07:40:03-04:00',
		updated_at: '2022-09-27T07:40:03-04:00',
		blackout_window: {},
		assets: [
			{
				id: 1,
				created_at: '2022-08-10T14:07:25-04:00',
				updated_at: '2022-08-10T14:07:25-04:00',
				display_id: 2,
				name: 'Dell Monitor',
				impact: {
					id: 1,
					name: 'low'
				},
				user: {}
			},
			{
				id: 2,
				created_at: '2022-08-10T14:07:25-04:00',
				updated_at: '2022-08-10T14:07:25-04:00',
				display_id: 3,
				name: 'Logitech Mouse',
				impact: {
					id: 1,
					name: 'low'
				},
				user: {}
			}
		],
		custom_fields: {
			custom_text: 'sample text content',
			custom_para: 'Some random text in paragraph field',
			custom_checkbox: true,
			custom_number: 123,
			custom_decimal: 41.5,
			cust_date_time: '2023-05-29T01:00:00-04:00',
			cust_dd_1: '~ Choice 2',
			custom_text_field: '',
			custom_paragraph: '',
			custom_checkbox_field: false,
			custom_number_field: ''
		},
		planning_fields: {
			custom_fields: {}
		},
		is_editable: true
	},
	{
		id: 4,
		human_display_id: 'CHN-4',
		subject: 'Routine server upgrade',
		status: 1,
		display_id: 4,
		status_name: 'Open',
		priority: 1,
		priority_name: 'Low',
		requester_id: 2,
		description: '<div>Hi guys, <br/><br/>We are doing Routine server upgrade. Please plan accordingly.<br/><br/>Regards<br/> Rachel<br/> </div> ',
		agent_id: null,
		group_id: 1,
		impact: 1,
		risk: 1,
		change_type: 1,
		planned_start_date: '2022-09-27T07:40:03-04:00',
		planned_end_date: '2022-09-28T07:40:03-04:00',
		department_id: null,
		category: 'Hardware',
		sub_category: 'Computer',
		item_category: 'MAC',
		description_text: 'We are doing Routine server upgrade. Please plan accordingly',
		approval_status: 4,
		change_window_id: null,
		created_at: '2022-09-27T07:40:03-04:00',
		updated_at: '2022-09-27T07:40:03-04:00',
		state_flow_id: 1,
		blackout_window: {},
		workspace_id: 30,
		attachments: [
			{
				id: 1,
				content_type: 'text/csv',
				size: 288,
				name: 'samsung_note_7_list.csv',
				attachment_url: '',
				created_at: '2021-04-04T08:00:20Z',
				updated_at: '2021-04-04T08:00:20Z',
			},
		],
		assets: [
			{
				id: 1,
				created_at: '2022-08-10T14:07:25-04:00',
				updated_at: '2022-08-10T14:07:25-04:00',
				display_id: 2,
				name: 'Dell Monitor',
				impact: {
					id: 1,
					name: 'low'
				},
				user: {}
			},
			{
				id: 2,
				created_at: '2022-08-10T14:07:25-04:00',
				updated_at: '2022-08-10T14:07:25-04:00',
				display_id: 3,
				name: 'Logitech Mouse',
				impact: {
					id: 1,
					name: 'low'
				},
				user: {}
			}
		],
		custom_fields: {
			custom_text: 'sample text content',
			custom_para: 'Some random text in paragraph field',
			custom_checkbox: true,
			custom_number: 123,
			custom_decimal: 41.5,
			cust_date_time: '2023-05-29T01:00:00-04:00',
			cust_dd_1: '~ Choice 2',
			custom_text_field: 'sample text content for custom_text_field',
			custom_paragraph: 'Some random text in custom_paragraph field',
			custom_checkbox_field: true,
			custom_number_field: 55
		},
		planning_fields: {
			custom_fields: {}
		},
		is_editable: true
	},
	{
		id: 5,
		is_escalated: false,
		business_calendar_id: null,
		sla_policy_id: null,
		trashed: false,
		cc_email: {
			cc_emails: [],
			fwd_emails: [],
			approvers_emails: [
				"esmacc2@yopmail.com"
			]
		},
		email_config_id: null,
		wf_event_id: null,
		planned: false,
		project_id: null,
		manual_dueby: false,
		import_id: null,
		escalation_level: null,
		approval_type: 1,
		assoc_release_id: 1,
		group_name: null,
		owner_name: null,
		assoc_assets: [
			1,
			2,
			3
		],
		agent_id: null,
		group_id: null,
		priority: 1,
		impact: 1,
		status: 1,
		risk: 1,
		change_type: 1,
		planned_start_date: "2024-03-21T07:40:11-04:00",
		planned_end_date: "2024-03-21T07:40:12-04:00",
		subject: "Getting ES3 back up to speed",
		department_id: null,
		category: null,
		sub_category: null,
		item_category: null,
		description: "<div>Hi Team, <br/><br/> One of our email servers, Exchange Server (ES3) has been acting up.  We tried rebooting it, but that didn’t help. We need to get it replaced ASAP. <br/><br/>Regards<br/> Jack<br/> </div>",
		description_text: null,
		workspace_id: 23,
		requester_id: 2,
		approval_status: 0,
		change_window_id: null,
		created_at: "2024-03-07T07:40:12-05:00",
		updated_at: "2024-03-08T05:06:41-05:00",
		attachments: [],
		blackout_window: {},
		human_display_id: "CHN-5",
		impact_name: "Low",
		deleted: false,
		display_id: 5,
		release_id: 4,
		requester: {
			active: false,
			address: null,
			avatar_url: "https://esmacc2-685828961817560449.int.myfreshworks.dev/api/v2/users/685829006330672393/image?variant=SMALL",
			created_at: "2024-03-07T07:39:36-05:00",
			custom_fields: {},
			deleted: false,
			department_names: [],
			description: null,
			email: "jack@freshservice.com",
			external_id: null,
			first_name: "Jack",
			forgotten: false,
			helpdesk_agent: false,
			id: 19,
			is_system: null,
			job_title: "Manager",
			language: "en",
			last_name: null,
			location_id: null,
			mobile: null,
			name: "Jack",
			phone: null,
			reporting_manager_id: null,
			time_format: "12h",
			time_zone: "Eastern Time (US & Canada)",
			updated_at: "2024-03-07T07:39:36-05:00",
			vip_user: false
		},
		status_name: "Open",
		priority_name: "Low",
		release: {
			id: 1,
			human_display_id: "REL-1",
			subject: "Replacing Exchange Server 3 (ES3)",
			status: 1,
			status_name: "Open",
			workspace_id: 23,
			priority: 1,
			priority_name: "Low",
			requester_id: 19,
			created_at: "2024-03-07T07:40:12-05:00",
			release_type: 1,
			release_type_name: "Minor",
			permissions: {
				can_detach_association: true
			}
		},
		custom_fields: {
			custom_text: 'sample text content',
			custom_para: 'Some random text in paragraph field',
			custom_checkbox: true,
			custom_number: 123,
			custom_decimal: 41.5,
			cust_date_time: '2023-05-29T01:00:00-04:00',
			cust_dd_1: '~ Choice 2',
			custom_text_field: 'sample text content for custom_text_field',
			custom_paragraph: 'Some random text in custom_paragraph field',
			custom_checkbox_field: true,
			custom_number_field: 55
		},
		change_id: 7,
		shared_attachment_ids: null,
		summary_status: {
			id: 1,
			name: "Open"
		},
		total_time_spent: "00:00:00",
		timer_active_agents: [],
		state_flow_id: 13,
		state_traversal: [
			1
		],
		cab_meeting_ids: [],
		force_authenticated: true,
		stats: {
			change_id: 7
		},
		cloud_files: []
	},
	{
		id: 6,
		human_display_id: 'CHN-6',
		subject: 'Upgrade Email Server',
		status: 1,
		display_id: 3,
		status_name: 'Open',
		priority: 1,
		priority_name: 'Low',
		requester_id: 2,
		description: '<div>Hi guys, <br/><br/>We have been facing issues when we try to reach Email Server 3. Looks like there is something wrong here.<br/><img><img src=""><img src="data:image/svg+xml;base64,PHN2ZyB4b"><img src="data:image/svg+xml;base64,PHN2ZyB4bWxucz0iaHR0cDovL3d3dy53My5vcmcvMjAwMC9zdmciIHZpZXdCb3g9IjAgMCAxMiAxMiI+PGNpcmNsZSBjeD0iNiIgY3k9IjYiIHI9IjQiIGZpbGw9InZhcigtLWNvbG9yLWljb24tc2VtYW50aWMtd2FybmluZykiLz48L3N2Zz4K"/><br/>Regards<br/> Rachel<br/> </div> ',
		agent_id: null,
		group_id: null,
		impact: 1,
		risk: 1,
		change_type: 1,
		planned_start_date: '2022-09-27T07:40:03-04:00',
		planned_end_date: '2022-09-28T07:40:03-04:00',
		department_id: null,
		category: null,
		sub_category: null,
		item_category: null,
		description_text: 'fds fsd fsd',
		approval_status: 4,
		change_window_id: null,
		created_at: '2022-09-27T07:40:03-04:00',
		updated_at: '2022-09-27T07:40:03-04:00',
		blackout_window: {},
		workspace_id: 23,
		assets: [],
		custom_fields: {
			custom_text: 'sample text content',
			custom_para: 'Some random text in paragraph field',
			custom_checkbox: true,
			custom_number: 123,
			custom_decimal: 41.5,
			cust_date_time: '2023-05-29T01:00:00-04:00',
			cust_dd_1: '~ Choice 2',
			custom_text_field: '',
			custom_paragraph: '',
			custom_checkbox_field: false,
			custom_number_field: ''
		},
		planning_fields: {
			custom_fields: {}
		},
		is_editable: true
	},
	{
		id: 7,
		human_display_id: 'CHN-7',
		subject: 'Upgrade Email Server Deleted',
		status: 1,
		display_id: 7,
		status_name: 'Open',
		priority: 1,
		priority_name: 'Low',
		requester_id: 2,
		description: '<div>Hi guys, <br/><br/>We have been facing issues when we try to reach Email Server 3. Looks like there is something wrong here.<br/><br/>Regards<br/> Rachel<br/> </div> ',
		agent_id: null,
		group_id: null,
		deleted: true,
		impact: 1,
		risk: 1,
		change_type: 1,
		planned_start_date: '2022-09-27T07:40:03-04:00',
		planned_end_date: '2022-09-28T07:40:03-04:00',
		department_id: null,
		category: null,
		sub_category: null,
		item_category: null,
		description_text: 'fds fsd fsd',
		approval_status: 4,
		change_window_id: null,
		created_at: '2022-09-27T07:40:03-04:00',
		updated_at: '2022-09-27T07:40:03-04:00',
		blackout_window: {},
		assets: [
			{
				id: 1,
				created_at: '2022-08-10T14:07:25-04:00',
				updated_at: '2022-08-10T14:07:25-04:00',
				display_id: 2,
				name: 'Dell Monitor',
				impact: {
					id: 1,
					name: 'low'
				},
				user: {}
			}
		],
		custom_fields: {
			custom_text: 'sample text content',
			custom_para: 'Some random text in paragraph field',
			custom_checkbox: true,
			custom_number: 123,
			custom_decimal: 41.5,
			cust_date_time: '2023-05-29T01:00:00-04:00',
			cust_dd_1: '~ Choice 2',
			custom_text_field: '',
			custom_paragraph: '',
			custom_checkbox_field: false,
			custom_number_field: ''
		},
		planning_fields: {
			custom_fields: {}
		},
		is_editable: true
	},
	{
		id: 8,
		human_display_id: 'CHN-8',
		subject: 'Change Template With Maintenance Window',
		status: 1,
		display_id: 2,
		status_name: 'Open',
		priority: 1,
		priority_name: 'Low',
		requester_id: 2,
		description: '<div>Hi guys, <br/><br/>We have been facing issues when we try to reach Email Server 3. Looks like there is something wrong here.<br/><br/>Regards<br/> Rachel<br/> </div> ',
		agent_id: null,
		group_id: null,
		impact: 1,
		risk: 1,
		change_type: 1,
		planned_start_date: null,
		planned_end_date: null,
		department_id: null,
		category: null,
		sub_category: null,
		item_category: null,
		description_text: 'fds fsd fsd',
		approval_status: 4,
		change_window_id: 1,
		created_at: '2022-09-27T07:40:03-04:00',
		updated_at: '2022-09-27T07:40:03-04:00',
		blackout_window: {},
		assets: [],
		custom_fields: {},
		planning_fields: {
			custom_fields: {}
		},
		is_editable: true,
		workspace_id: 23
	},
];
