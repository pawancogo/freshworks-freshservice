export default [
    {
        workspace: {
            "id": 7,
            "name": "IT",
            "description": "IT description",
            "primary": false,
            "state": "draft",
            "preferences": {
                "logo_id": 5
            },
            "template_type": "it",
            "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
            "agent_ids": [14, 15, 17],
            "restricted": false,
            "deletable_workspace": true
        }
    },
    {
        "workspace": {
            "id": 8,
            "name": "HR Admin",
            "description": "Best for managing HR cases including employee onboarding and offboarding",
            "primary": true,
            "state": "active",
            "preferences": {
                "logo_id": 1
            },
            "agent_ids": [14, 15, 17],
            "restricted": false,
            "template_type": "hr",
            "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
            "deletable_workspace": true,
            "publishable_workspace": true
        }
    },
    {
        "workspace": {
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
            "restricted": true,
            "deletable_workspace": true,
            "publishable_workspace": true
        }
    },
    {
        "workspace": {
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
            "agent_ids": [15],
            "restricted": false,
            "deletable_workspace": true,
            "publishable_workspace": true
        }
    },
    {
        "workspace": {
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
        }
    },
    {
        "workspace": {
            "id": 23,
            "name": "Test workspace",
            "description": "Test workspace description",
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
    },
    {
        "workspace": {
            "id": 24,
            "name": "Test workspace 2",
            "description": "Test workspace description 2",
            "primary": false,
            "state": "active",
            "preferences": {
                "logo_id": 6
            },
            "template_type": "blank_template",
            "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
            "agent_ids": [14, 15, 17],
            "restricted": false,
            "deletable_workspace": true,
            "publishable_workspace": true
        }
    },
    {
        "workspace": {
            "id": 42,
            "name": "Sample Restricted workspace",
            "description": "Sample Restricted workspace description",
            "primary": false,
            "state": "active",
            "preferences": {
                "logo_id": 5
            },
            "template_type": "blank_template",
            "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
            "agent_ids": [14, 15, 17],
            "restricted": true,
            "deletable_workspace": false,
            "publishable_workspace": false
        }
    },
    {
        "workspace": {
            "id": 31,
            "name": "Sample Test workspace",
            "description": "Sample Test workspace description",
            "primary": false,
            "state": "active",
            "preferences": {
                "logo_id": 5
            },
            "template_type": "blank_template",
            "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
            "agent_ids": [18],
            "restricted": false,
            "deletable_workspace": false,
            "publishable_workspace": false
        }
    }
]
