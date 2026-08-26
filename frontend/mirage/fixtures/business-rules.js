export default [
  {
    "id": 1,
    "created_at": "2021-12-08T14:40:41+05:30",
    "updated_at": "2021-12-08T14:40:48+05:30",
    "name": "ember br rule",
    "module_type": "ticket",
    "item_id": null,
    "user_type": "both",
    "form_type": "both",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data":
    {
      "all": [
        {
          "name": "status",
          "value": "3",
          "operator": "is",
          "evaluate_on": "ticket"
        }]
    },
    "action_data":
    {
      "action": [
        {
          "name": ["ticket_type", "source", "urgency", "impact"],
          "property": "disable"
        },
        {
          "name": ["category"],
          "property": "mandate"
        },
        {
          "name": ["priority", "source", "cust_text", "config_item_ids"],
          "property": "hide"
        },
        {
          "name": ["attachment_ids", "priority"],
          "property": "show"
        },
        {
          "name": ["priority"],
          "property": "unmandate"
        },
        {
          "name": ["priority"],
          "property": "enable"
        },
        {
          "name": ["customFields.lf_custom_lookup_depts"],
          "values": [9089, 9088, 9084],
          "property": "populate"
        },
        {
          "name": ["customFields.msf_lf_department_custom_multi_lookup"],
          "values": [9089, 9088, 9084],
          "property": "populate"
        },
        {
          "name": ["category"],
          "values": [{
            "display_id": 58,
            "nested_options": [{
              "display_id": 59,
              "nested_options": [{
                "display_id": 60,
                "nested_options": null
              },
              {
                "display_id": 61,
                "nested_options": null
              }]
            }]
          }],
          "property": "populate",
          "nested_levels": ["sub_category", "item_category"]
        },
        {
          "name": ["customFields.lf_location_lookup"],
          "values": [1, 5],
          "property": "populate"
        },
        {
          "name": ["customFields.lf_location_lookup"],
          "values": [11, 13],
          "property": "remove"
        },
        {
          "name": ["group_id"],
          "values": [1, 2, 3, 4],
          "property": "remove"
        },
        {
          "name": ["department_id"],
          "values": [2, 5],
          "property": "remove"
        },
        {
          "name": ["attachment_ids"],
          "property": "mandate"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  }
]

// Workspace specific business rule
const workspaceBusinessRules = [
  {
    id: 1,
    created_at: "2023-01-17T16:20:32+05:30",
    updated_at: "2023-01-17T16:20:37+05:30",
    name: "Hide Urgency",
    workspace_id: 8,
    module_type: "ticket",
    item_id: null,
    user_type: "agent",
    form_type: "new_form",
    state: "active",
    rule_type: "client_side",
    description: "",
    condition_data: {
      all: null
      },
    action_data: {
      action: [
          {
          name: [
            "urgency"
            ],
          property: "hide"
          }
        ]
      },
    is_reversible: true,
    is_validation: false
  },
  {
    id: 2,
    created_at: "2023-01-17T16:20:32+05:30",
    updated_at: "2023-01-17T16:20:37+05:30",
    name: "Hide Resolution notes when status is open",
    workspace_id: 8,
    module_type: "ticket",
    item_id: null,
    user_type: "agent",
    form_type: "new_form",
    state: "active",
    rule_type: "client_side",
    description: "",
    condition_data:
    {
      all: [
        {
          name: "status",
          value: "2",
          operator: "is",
          evaluate_on: "ticket"
        }
      ]
    },
    action_data: {
      action: [
          {
          name: [
            "resolution_notes_data"
            ],
          property: "hide"
          }
        ]
      },
    is_reversible: true,
    is_validation: false
  },
  {
    "id": 659,
    "created_at": "2024-12-03T11:54:05+05:30",
    "updated_at": "2024-12-03T16:43:31+05:30",
    "name": "If urgency is not high, hide custom number field",
    "workspace_id": 2,
    "module_type": "ticket",
    "item_id": null,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "urgency",
          "value": [
            "3"
          ],
          "operator": "does_not_include",
          "evaluate_on": "ticket"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customFields.cust_number"
          ],
          "property": "hide"
        }
      ]
    },
    "is_reversible": true,
    "is_validation": false
  },
  {
    "id": 659,
    "created_at": "2024-12-03T11:54:05+05:30",
    "updated_at": "2024-12-03T16:43:31+05:30",
    "name": "If urgency is not high, hide custom number",
    "workspace_id": 2,
    "module_type": "ticket",
    "item_id": null,
    "user_type": "agent",
    "form_type": "new_form",
    "state": "active",
    "rule_type": "client_side",
    "description": "",
    "condition_data": {
      "all": [
        {
          "name": "urgency",
          "value": [
            "3"
          ],
          "operator": "does_not_include",
          "evaluate_on": "ticket"
        }
      ]
    },
    "action_data": {
      "action": [
        {
          "name": [
            "customFields.cust_number"
          ],
          "property": "hide"
        }
      ]
    },
    "is_reversible": false,
    "is_validation": false
  },
  {
      "id": 660,
      "created_at": "2024-12-03T11:59:17+05:30",
      "updated_at": "2024-12-03T16:43:51+05:30",
      "name": "If category is hardware, non mandate custom number",
      "workspace_id": 2,
      "module_type": "ticket",
      "item_id": null,
      "user_type": "agent",
      "form_type": "new_form",
      "state": "active",
      "rule_type": "client_side",
      "description": "",
      "condition_data": {
          "all": [
              {
                  "name": "category",
                  "value": "Hardware",
                  "operator": "is",
                  "evaluate_on": "ticket"
              }
          ]
      },
      "action_data": {
          "action": [
              {
                  "name": [
                      "customFields.cust_number"
                  ],
                  "property": "mandate"
              }
          ]
      },
      "is_reversible": false,
      "is_validation": false
  }
]

export { workspaceBusinessRules };