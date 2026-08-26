export default [
	{
			"id": 1,
			"name": "HR Admin",
			"description": "Best for managing HR cases including employee onboarding and offboarding",
			"primary": true,
			"state": "active",
			"template_type": "hr",
			"workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
			"agent_ids": [],
			"restricted": false,
			"deletable_workspace": true,
			"publishable_workspace": true
	},
	{
			"id": 11,
			"name": "Finance Admin",
			"description": "Best for managing finance and accounting related issues and service requests test ",
			"primary": false,
			"state": "active",
			"preferences": {
					"logo_id": 2
			},
			"template_type": "finance",
			"workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
			"agent_ids": [14, 15, 17],
			"restricted": false,
			"deletable_workspace": true,
			"publishable_workspace": true
	},
	{
			"id": 9,
			"name": "Facilities Admin",
			"description": "Best for managing HR cases including employee onboarding and offboarding",
			"primary": false,
			"state": "active",
			"preferences": {
					"logo_id": 3
			},
			"template_type": "facilities",
			"workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
			"agent_ids": [14, 15, 17],
			"restricted": false,
			"deletable_workspace": true,
			"publishable_workspace": true
	},
	{
			"id": 12,
			"name": "Legal Admin",
			"description": "Best for managing finance and accounting related issues and service requests test ",
			"primary": false,
			"state": "active",
			"preferences": {
					"logo_id": 4
			},
			"template_type": "legal",
			"workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
			"agent_ids": [14, 15, 17],
			"restricted": false,
			"deletable_workspace": true,
			"publishable_workspace": true
	},
	{
			"id": 23,
			"name": "Test workspace",
			"description": "Test workspace description",
			"primary": false,
			"state": "draft",
			"preferences": {
					"logo_id": 5,
					"business_function": "it"
			},
			"template_type": "blank_template",
			"workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
			"agent_ids": [14, 15, 17],
			"restricted": false,
			"deletable_workspace": true,
			"publishable_workspace": true
	},
	{
			"id": 30,
			"name": "Sample IT workspace",
			"description": "Sample IT workspace description",
			"primary": false,
			"state": "draft",
			"preferences": {
					"logo_id": 5
			},
			"template_type": "blank_template",
			"workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
			"agent_ids": [14, 15, 17],
			"restricted": false,
			"deletable_workspace": true,
			"publishable_workspace": true
	}
];
