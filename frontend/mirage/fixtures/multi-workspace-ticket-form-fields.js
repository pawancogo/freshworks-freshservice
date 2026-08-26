const GLOBAL_WS_FIELDS = [
  {
    "id": 21000408673,
    "label": "Workspace",
    "description": "Default Workspace",
    "field_type": "default_workspace",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-10T14:28:16+05:30",
    "position": 0,
    "required_for_closure": true,
    "name": "workspace_id",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "Issue related to",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [
      {
        "agent_ids": [
          21001449281,
          21001422511,
          21001422513,
          21001444318
        ],
        "created_at": "2023-01-03T12:28:57+05:30",
        "description": null,
        "id": 1,
        "name": "Global",
        "preferences": {},
        "primary": false,
        "restricted": false,
        "state": "active",
        "template_type": "global",
        "workspace_logo": null
      },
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
        "workspace_logo": null,
        "agent_ids": [14, 15, 17],
        "restricted": false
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
        "workspace_logo": null,
        "agent_ids": [14, 15, 17],
        "restricted": false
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
        "workspace_logo": null,
        "agent_ids": [14, 15, 17],
        "restricted": false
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
        "workspace_logo": null,
        "agent_ids": [14, 15, 17],
        "restricted": false
      },
      {
        "id": 23,
        "name": "Test workspace",
        "description": "Test workspace description",
        "primary": false,
        "state": "draft",
        "preferences": {
            "logo_id": 5
        },
        "template_type": "blank_template",
        "workspace_logo": null,
        "agent_ids": [14, 15, 17],
        "restricted": false
      }
    ],
    "nested_fields": [],
    "sections": [],
    "workspace_id": null,
    "export_label": "Workspace",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408660,
    "label": "Requester",
    "description": "Ticket requester",
    "field_type": "default_requester",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 1,
    "required_for_closure": false,
    "name": "requester",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "Requester",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "portal_cc": false,
    "portalcc_to": "company",
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Requester",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408661,
    "label": "Subject",
    "description": "Ticket subject",
    "field_type": "default_subject",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 2,
    "required_for_closure": false,
    "name": "subject",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "Subject",
    "required_for_customers": true,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Subject",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408662,
    "label": "Source",
    "description": "Ticket source",
    "field_type": "default_source",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 3,
    "required_for_closure": false,
    "name": "source",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Source",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "belongs_to_section": false,
    "choices": [
      {
        "id": 3,
        "value": "Phone",
        "visible": true
      },
      {
        "id": 1,
        "value": "Email",
        "visible": true
      },
      {
        "id": 2,
        "value": "Portal",
        "visible": true
      },
      {
        "id": 4,
        "value": "Chat",
        "visible": true
      }
    ],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Source",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408672,
    "label": "Type",
    "description": "Ticket type",
    "field_type": "default_ticket_type",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 3,
    "required_for_closure": false,
    "name": "ticket_type",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Type",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "belongs_to_section": false,
    "choices": [
      {
        "id": 21000143284,
        "value": "Incident"
      },
      {
        "id": 21000143285,
        "value": "Service Request"
      },
      {
        "id": 21000143286,
        "value": "Case"
      },
      {
        "id": 21000143287,
        "value": "Query"
      },
      {
        "id": 21000143288,
        "value": "Issue"
      },
      {
        "id": 21000143289,
        "value": "Request"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Type",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408663,
    "label": "Status",
    "description": "Ticket status",
    "field_type": "default_status",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 4,
    "required_for_closure": false,
    "name": "status",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": false,
    "label_for_customers": "Status",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [
      {
        "id": 2,
        "value": "Open",
        "requester_display_value": "Being Processed",
        "stop_sla_timer": false
      },
      {
        "id": 3,
        "value": "Pending",
        "requester_display_value": "Awaiting your Reply",
        "stop_sla_timer": true
      },
      {
        "id": 4,
        "value": "Resolved",
        "requester_display_value": "This ticket has been Resolved",
        "stop_sla_timer": true
      },
      {
        "id": 5,
        "value": "Closed",
        "requester_display_value": "This ticket has been Closed",
        "stop_sla_timer": true
      }
    ],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Status",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408664,
    "label": "Urgency",
    "description": "Ticket urgency",
    "field_type": "default_urgency",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 5,
    "required_for_closure": false,
    "name": "urgency",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Urgency",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "belongs_to_section": false,
    "choices": [
      {
        "id": 1,
        "value": "Low"
      },
      {
        "id": 2,
        "value": "Medium"
      },
      {
        "id": 3,
        "value": "High"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Urgency",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408665,
    "label": "Impact",
    "description": "Ticket impact",
    "field_type": "default_impact",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 6,
    "required_for_closure": false,
    "name": "impact",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Impact",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "belongs_to_section": false,
    "choices": [
      {
        "id": 1,
        "value": "Low"
      },
      {
        "id": 2,
        "value": "Medium"
      },
      {
        "id": 3,
        "value": "High"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Impact",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408666,
    "label": "Priority",
    "description": "Ticket priority",
    "field_type": "default_priority",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 7,
    "required_for_closure": false,
    "name": "priority",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": false,
    "label_for_customers": "Priority",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "belongs_to_section": false,
    "choices": [
      {
        "id": 1,
        "value": "Low"
      },
      {
        "id": 2,
        "value": "Medium"
      },
      {
        "id": 3,
        "value": "High"
      },
      {
        "id": 4,
        "value": "Urgent"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Priority",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408667,
    "label": "Group",
    "description": "Ticket group",
    "field_type": "default_group",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 8,
    "required_for_closure": false,
    "name": "group",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Group",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Group",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408668,
    "label": "Agent",
    "description": "Agent",
    "field_type": "default_agent",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 9,
    "required_for_closure": false,
    "name": "agent",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Assigned to",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Agent",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408669,
    "label": "Department",
    "description": "Select the department, the ticket belongs to.",
    "field_type": "default_department",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 10,
    "required_for_closure": false,
    "name": "department",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Department",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "belongs_to_section": false,
    "choices": [
      {
        "id": 21000272098,
        "value": "Customer Support"
      },
      {
        "id": 21000272096,
        "value": "Development"
      },
      {
        "id": 21000272099,
        "value": "Finance"
      },
      {
        "id": 21000272100,
        "value": "HR"
      },
      {
        "id": 21000272102,
        "value": "IT"
      },
      {
        "id": 21000272101,
        "value": "Operations"
      },
      {
        "id": 21000272097,
        "value": "Sales"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Department",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408670,
    "label": "Description",
    "description": "Ticket description",
    "field_type": "default_description",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 11,
    "required_for_closure": false,
    "name": "description",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "Description",
    "required_for_customers": true,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Description",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408671,
    "label": "Category",
    "description": "Ticket category",
    "field_type": "default_category",
    "created_at": "2023-01-03T12:28:58+05:30",
    "updated_at": "2023-01-03T12:28:58+05:30",
    "position": 12,
    "required_for_closure": false,
    "name": "category",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Category",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "belongs_to_section": false,
    "choices": [
      {
        "id": 21000920061,
        "display_id": 108,
        "value": "Legal Review - Customer Documents",
        "label": "Legal Review - Customer Documents",
        "nested_options": [
          {
            "id": 21000920062,
            "display_id": 109,
            "value": "NDA",
            "label": "NDA",
            "nested_options": []
          },
          {
            "id": 21000920063,
            "display_id": 110,
            "value": "POC",
            "label": "POC",
            "nested_options": []
          },
          {
            "id": 21000920064,
            "display_id": 111,
            "value": "EULA",
            "label": "EULA",
            "nested_options": []
          },
          {
            "id": 21000920065,
            "display_id": 112,
            "value": "SOW",
            "label": "SOW",
            "nested_options": []
          },
          {
            "id": 21000920066,
            "display_id": 113,
            "value": "MSA",
            "label": "MSA",
            "nested_options": []
          }
        ]
      }
    ],
    "nested_fields": [
      {
        "name": "sub_category",
        "id": 21000061926,
        "label": "Sub-Category",
        "label_in_portal": "Sub-Category",
        "level": 2,
        "description": "Ticket Sub Category",
        "created_at": "2023-01-03T12:28:58+05:30",
        "updated_at": "2023-01-03T12:28:58+05:30",
        "field_id": 21000408671,
        "export_label": "Sub-Category"
      },
      {
        "name": "item_category",
        "id": 21000061927,
        "label": "Item",
        "label_in_portal": "Item",
        "level": 3,
        "description": "Ticket Item",
        "created_at": "2023-01-03T12:28:58+05:30",
        "updated_at": "2023-01-03T12:28:58+05:30",
        "field_id": 21000408671,
        "export_label": "Item"
      }
    ],
    "sections": [],
    "workspace_id": 1,
    "export_label": "Category",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": null,
    "deleted": false
  },
  {
    "id": 21000408683,
    "label": "Cust 2",
    "description": "",
    "field_type": "custom_lookup",
    "created_at": "2023-02-01T12:16:14-05:00",
    "updated_at": "2023-02-01T12:16:14-05:00",
    "position": 13,
    "required_for_closure": false,
    "name": "cust_2",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "Cust 2",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 8,
    "export_label": "Cust 2",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": {
      "data_source": 6,
      "link": "/lookup_choices?field_name=cust_2&module=ticket"
    },
    "deleted": false
  }
];

const HR_WS_TICKET_FORM_FIELDS = [
  ...GLOBAL_WS_FIELDS,
  {
    "id": 21000408682,
    "label": "Cust 1",
    "description": "",
    "field_type": "custom_text",
    "created_at": "2023-02-01T12:16:14-05:00",
    "updated_at": "2023-02-01T12:16:14-05:00",
    "position": 13,
    "required_for_closure": false,
    "name": "cust_1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "Cust 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 8,
    "export_label": "Cust 1",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": {
      "data_source": 6,
      "link": "/lookup_choices?field_name=cust_1&module=ticket"
    },
    "deleted": false
  }
];

const FINANCE_WS_TICKET_FORM_FIELDS = [
  ...GLOBAL_WS_FIELDS,
  {
    "id":111688,
    "label":"L1",
    "description":"",
    "field_type":"nested_field",
    "created_at":"2023-02-02T06:55:23-05:00",
    "updated_at":"2023-02-02T06:55:23-05:00",
    "position":5,
    "required_for_closure":false,
    "name":"l1",
    "default_field":false,
    "required_for_agents":false,
    "customers_can_edit":true,
    "label_for_customers":"L1",
    "required_for_customers":false,
    "displayed_to_customers":true,
    "belongs_to_section":false,
    "choices":[
      {
        "id":205581,
        "value":"category 1",
        "display_id":43,
        "label":"category 1",
        "nested_options":[
          {
            "id":205582,
            "value":"subcategory 1",
            "display_id":44,
            "label":"subcategory 1",
            "nested_options":[
              {
                "id":205583,
                "value":"item 1",
                "display_id":45,
                "label":"item 1",
                "nested_options":[]
              }
            ]
          }
        ]
      }
    ],
    "nested_fields":[
      {
        "name":"l2",
        "id":21166,
        "label":"L2",
        "label_in_portal":"L2",
        "level":2,
        "description":"",
        "created_at":"2023-02-02T06:55:23-05:00",
        "updated_at":"2023-02-02T06:55:23-05:00",
        "field_id":111688,
        "export_label":"L2"
      },
      {
        "name":"l3",
        "id":21167,
        "label":"L3",
        "label_in_portal":"L3",
        "level":3,
        "description":"",
        "created_at":"2023-02-02T06:55:24-05:00",
        "updated_at":"2023-02-02T06:55:24-05:00",
        "field_id":111688,
        "export_label":"L3"
      }
    ],
    "sections":[],
    "workspace_id": 11,
    "export_label":"L1",
    "content":null,
    "displayed_to_agents":true,
    "lookup_config":null,
    "deleted":false
  }
];

export default GLOBAL_WS_FIELDS;
export  { FINANCE_WS_TICKET_FORM_FIELDS, HR_WS_TICKET_FORM_FIELDS };
