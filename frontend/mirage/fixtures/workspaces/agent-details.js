export default [
	{
		"member_of": [
			{
				"group_id": 3,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 2,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 1,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 8,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 4,
				"restricted_group": false,
				"leader": false
			}
		],
		"observer_of": [
			{
				"group_id": 5,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 6,
				"restricted_group": false,
				"leader": false
			}
		],
		"roles_and_scope": [
			{
				"role_id": 76000110051,
				"role_name": "Account Admin",
				"scope": 0,
				"group_id": [],
				"workspace_id": 20
			},
			{
				"role_id": 76000110052,
				"role_name": "IT Agent",
				"scope": 0,
				"group_id": [],
				"workspace_id": 20
			},
			{
				"role_id": 76000110069,
				"role_name": "Workspace Admin",
				"scope": 0,
				"group_id": [],
				"workspace_id": 20
			},
			{
				"role_id": 76000110064,
				"role_name": "Business Team Supervisor",
				"scope": 0,
				"group_id": [],
				"workspace_id": 20
			},
			{
				"role_id": 76000110053,
				"role_name": "IT Supervisor",
				"scope": 0,
				"group_id": [],
				"workspace_id": 20
			}
		]
	},
	{
		"member_of": [
			{
				"group_id": 16,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 12,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 13,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 14,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 15,
				"restricted_group": false,
				"leader": false
			}
		],
		"observer_of": [
			{
				"group_id": 17,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 18,
				"restricted_group": false,
				"leader": false
			}
		],
		"roles_and_scope": [
			{
				"role_id": 76000110051,
				"role_name": "Account Admin",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110052,
				"role_name": "IT Agent",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110069,
				"role_name": "Workspace Admin",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110064,
				"role_name": "Business Team Supervisor",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110053,
				"role_name": "IT Supervisor",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"group_id": [],
				"role_id": 76000110067,
				"role_name": "Freddy Copilot",
				"scope": 0,
				"workspace_id": 12
			}
		]
	},
	{
		"member_of": [
			{
				"group_id": 16,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 12,
				"restricted_group": false,
				"leader": false
			}
		],
		"observer_of": [
			{
				"group_id": 13,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 14,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 15,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 17,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 18,
				"restricted_group": false,
				"leader": false
			}
		],
		"roles_and_scope": [
			{
				"role_id": 76000110051,
				"role_name": "Account Admin",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110052,
				"role_name": "IT Agent",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110069,
				"role_name": "Workspace Admin",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110064,
				"role_name": "Business Team Supervisor",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110053,
				"role_name": "IT Supervisor",
				"scope": 2,
				"group_id": [12, 16],
				"workspace_id": 12
			},
			{
				"group_id": [],
				"role_id": 76000110067,
				"role_name": "Freddy Copilot",
				"scope": 0,
				"workspace_id": 12
			}
		]
	},
	{
		"member_of": [
			{
				"group_id": 12,
				"restricted_group": true,
				"leader": true
			},
			{
				"group_id": 13,
				"restricted_group": true,
				"leader": true
			},
			{
				"group_id": 14,
				"restricted_group": true,
				"leader": true
			},
			{
				"group_id": 15,
				"restricted_group": true,
				"leader": true
			},
			{
				"group_id": 16,
				"restricted_group": true,
				"leader": true
			}
		],
		"observer_of": [
			{
				"group_id": 17,
				"restricted_group": false,
				"leader": false
			},
			{
				"group_id": 18,
				"restricted_group": false,
				"leader": false
			}
		],
		"sole_leader_in_groups": [12, 13, 14, 15, 16],
		"current_workspace_sole_leader_groups": [
			{
				"group_edit_url": "/ws/12/admin/agent_groups/12/edit",
				"id": 12,
				"text": "Legal - Capacity Management Team"
			},
			{
				"group_edit_url": "/ws/12/admin/agent_groups/13/edit",
				"id": 13,
				"text": "Legal - Change Team"
			},
			{
				"group_edit_url": "/ws/12/admin/agent_groups/14/edit",
				"id": 14,
				"text": "Legal - Database Team"
			},
			{
				"group_edit_url": "/ws/12/admin/agent_groups/15/edit",
				"id": 15,
				"text": "Legal - Hardware Team"
			},
			{
				"group_edit_url": "/ws/12/admin/agent_groups/16/edit",
				"id": 16,
				"text": "Legal - Incident Team"
			}
		],
		"roles_and_scope": [
			{
				"role_id": 76000110051,
				"role_name": "Account Admin",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110052,
				"role_name": "IT Agent",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110069,
				"role_name": "Workspace Admin",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110064,
				"role_name": "Business Team Supervisor",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"role_id": 76000110053,
				"role_name": "IT Supervisor",
				"scope": 0,
				"group_id": [],
				"workspace_id": 12
			},
			{
				"group_id": [],
				"role_id": 76000110067,
				"role_name": "Freddy Copilot",
				"scope": 0,
				"workspace_id": 12
			}
		]
	}
]
