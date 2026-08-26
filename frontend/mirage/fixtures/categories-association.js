export default {
  categoriesWithWorkspace: [
    {
      id: 1,
      created_at: "2019-10-18T22:26:59+05:30",
      updated_at: "2019-10-18T22:26:59+05:30",
      name: "Default Category",
      description:
        "All emails sent to kbase@localhost.freshservice-dev.com will be stored here as drafts",
      default_category: true,
      position: 1,
      workspace_id: 8,
      workspace : {
        "id": 8,
        "name": "HR Admin",
        "preferences": {
            "logo_id": 1
        },
        "template_type": "hr",
        "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico"
      }
    },
    {
      id: 2,
      created_at: "2020-04-27T14:07:35+05:30",
      updated_at: "2020-04-27T14:07:35+05:30",
      name: "Test Category",
      description: "Test Category",
      default_category: false,
      position: 2,
      folderIds: [1, 3, 4, 5, 6],
      workspace_id: 9,
      workspace: {
        "id": 9,
        "name": "Facilities Admin",
        "preferences": {
            "logo_id": 3
        },
        "template_type": "facilities",
        "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico"
      }
    },
    {
      id: 3,
      created_at: "2020-04-27T14:07:35+05:30",
      updated_at: "2020-04-27T14:07:35+05:30",
      name: "malware",
      description: "malware",
      default_category: false,
      position: 3,
      workspace_id: 11,
      workspace: {
        "id": 11,
        "name": "Finance Admin",
        "preferences": {
            "logo_id": 2
        },
        "template_type": "finance",
        "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico"
      }
    },
    {
      id: 4,
      created_at: "2020-04-27T14:07:35+05:30",
      updated_at: "2020-04-27T14:07:35+05:30",
      name: "External Articles Category",
      description: "External Articles Category",
      default_category: false,
      position: 4,
      workspace_id: 11,
      workspace: {
        "id": 11,
        "name": "Finance Admin",
        "preferences": {
            "logo_id": 2
        },
        "template_type": "finance",
        "workspace_logo": "http://localhost.freshservice-dev.com:3000/assets/logos/misc/workspace_logo.ico"
      }
    }
  ]
};
