export default {
  "workspaces": [
      {
          "id": 8,
          "name": "HR Admin",
          "description": "Best for managing HR cases including employee onboarding and offboarding",
          "primary": true,
          "state": "active",
          "preferences": {
              "logo_id": 1
          },
          "template_type": "hr",
          "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
          "agent_ids": [14, 15, 17],
          "restricted": false,
          "deletable_workspace": true,
          "publishable_workspace": true,
            "managers": [
                {
                    "agent_id": 14,
                    "first_name": "John",
                    "last_name": "Doe"
                },
                {
                    "agent_id": 15,
                    "first_name": "Jane",
                    "last_name": "Smith"
                },
                {
                    "agent_id": 17,
                    "first_name": "Alice",
                    "last_name": "Johnson"
                }
            ]
      },
      {
          "id": 11,
          "name": "Finance Admin",
          "description": "Best for managing finance and accounting related issues and service requests test ",
          "primary": false,
          "state": "active",
          "preferences": {
              "logo_id": 2,
              "logo_icon": "ws-icon-2"
          },
          "template_type": "finance",
          "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
          "agent_ids": [14, 15, 17],
          "restricted": false,
          "deletable_workspace": true,
          "publishable_workspace": true,
          "managers": [
            {
                "agent_id": 14,
                "first_name": "John",
                "last_name": "Doe"
            }
        ]
      },
      {
          "id": 9,
          "name": "Facilities Admin",
          "description": "Best for managing HR cases including employee onboarding and offboarding",
          "primary": false,
          "state": "active",
          "preferences": {
              "logo_id": 3,
              "logo_icon": "ws-icon-3"
          },
          "template_type": "facilities",
          "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
          "agent_ids": [15],
          "restricted": false,
          "deletable_workspace": true,
          "publishable_workspace": true,
          "managers": []
      },
      {
          "id": 12,
          "name": "Legal Admin",
          "description": "Best for managing finance and accounting related issues and service requests test ",
          "primary": false,
          "state": "active",
          "preferences": {
              "logo_id": 4,
              "logo_icon": "ws-icon-4"
          },
          "template_type": "legal",
          "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
          "agent_ids": [14, 15, 17],
          "restricted": false,
          "deletable_workspace": true,
          "publishable_workspace": true,
          "managers": []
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
          "agent_ids": [14, 15, 16, 17],
          "restricted": false,
          "deletable_workspace": true,
          "publishable_workspace": true,
          "managers": []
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
          "publishable_workspace": true,
          "managers": []
      },
      {
        "id": 31,
        "name": "Sample Test workspace",
        "description": "Sample Test workspace description",
        "primary": false,
        "state": "draft",
        "preferences": {
            "logo_id": 5
        },
        "template_type": "blank_template",
        "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico",
        "agent_ids": [16],
        "restricted": false,
        "deletable_workspace": true,
        "publishable_workspace": true,
        "managers": []
    }
  ]
}