export default [
  {
    "id": 1,
    "label": "Requester",
    "description": "Ticket requester",
    "field_type": "default_requester",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-28T20:29:21+05:30",
    "position": 1,
    "required_for_closure": false,
    "name": "requester",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "Requester",
    "required_for_customers": true,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "portal_cc": false,
    "portalcc_to": "company",
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "Requester",
    "column_name": null,
    "field_options": {
      "portalcc": false,
      "portalcc_to": "company"
    }
  },
  {
    "id": 2,
    "label": "Subject",
    "description": "Ticket subject",
    "field_type": "default_subject",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-28T20:29:21+05:30",
    "position": 2,
    "required_for_closure": false,
    "name": "subject",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "Subject",
    "required_for_customers": true,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "Subject",
    "column_name": null,
    "field_options": null
  },
  {
    "id": 3,
    "label": "Type",
    "description": "Ticket type",
    "field_type": "default_ticket_type",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-28T20:29:21+05:30",
    "position": 3,
    "required_for_closure": false,
    "name": "ticket_type",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Type",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 1,
        "value": "Incident"
      },
      {
        "id": 2,
        "value": "Service Request"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "export_label": "Type",
    "column_name": null,
    "field_options": null
  },
  {
    "id": 12,
    "label": "Description",
    "description": "Ticket description",
    "field_type": "default_description",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-29T10:17:42+05:30",
    "position": 4,
    "required_for_closure": false,
    "name": "description",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "Description",
    "required_for_customers": true,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "Description",
    "column_name": null,
    "field_options": {
      "meta": {
        "visible_in_approvals_page": true
      }
    }
  },
  {
    "id": 4,
    "label": "Source",
    "description": "Ticket source",
    "field_type": "default_source",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-29T10:17:43+05:30",
    "position": 5,
    "required_for_closure": false,
    "name": "source",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Source",
    "required_for_customers": false,
		"displayed_to_customers": false,
    "displayed_to_agents": true,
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
      },
      {
        "id": 5,
				"value": "Feedback Widget",
				"visible": true
      },
      {
        "id": 6,
				"value": "Yammer",
				"visible": true
      },
      {
        "id": 7,
				"value": "AWS CloudWatch",
				"visible": true
      },
      {
        "id": 8,
				"value": "PagerDuty",
				"visible": true
      },
      {
        "id": 9,
				"value": "Walk-up",
				"visible": true
      },
      {
        "id": 10,
				"value": "Slack",
				"visible": true
      },
      {
        "id": 12,
				"value": "Workplace",
				"visible": true
      },
      {
        "id": 13,
				"value": "Employee Onboarding",
				"visible": true
      },
      {
        "id": 14,
        "value": "Alert",
        "visible": true
      },
      {
        "id": 15,
				"value": "MS Teams",
				"visible": true
      }
    ],
    "nested_fields": [],
    "sections": [],
    "export_label": "Source",
    "column_name": null,
    "field_options": {
      "visible_to_agents": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 5,
    "label": "Status",
    "description": "Ticket status",
    "field_type": "default_status",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-29T10:17:44+05:30",
    "position": 6,
    "required_for_closure": false,
    "name": "status",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": false,
    "label_for_customers": "Status",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 2,
        "value": "Open",
        "requester_display_value": "Being Processed"
      },
      {
        "id": 3,
        "value": "Pending",
        "requester_display_value": "Awaiting your Reply"
      },
      {
        "id": 4,
        "value": "Resolved",
        "requester_display_value": "This ticket has been Resolved"
      },
      {
        "id": 5,
        "value": "Closed",
        "requester_display_value": "This ticket has been Closed"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "export_label": "Status",
    "column_name": null,
    "field_options": {
      "meta": {
        "visible_in_approvals_page": true
      }
    }
  },
  {
    "id": 6,
    "label": "Urgency",
    "description": "Ticket urgency",
    "field_type": "default_urgency",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-29T10:17:44+05:30",
    "position": 7,
    "required_for_closure": false,
    "name": "urgency",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Urgency",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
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
    "export_label": "Urgency",
    "column_name": null,
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 7,
    "label": "Impact",
    "description": "Ticket impact",
    "field_type": "default_impact",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-29T10:17:44+05:30",
    "position": 8,
    "required_for_closure": false,
    "name": "impact",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Impact",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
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
    "export_label": "Impact",
    "column_name": null,
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 8,
    "label": "Priority",
    "description": "Ticket priority",
    "field_type": "default_priority",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-29T10:17:45+05:30",
    "position": 9,
    "required_for_closure": false,
    "name": "priority",
    "default_field": true,
    "required_for_agents": true,
    "customers_can_edit": false,
    "label_for_customers": "Priority",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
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
    "export_label": "Priority",
    "column_name": null,
    "field_options": {
      "meta": {
        "visible_in_approvals_page": true
      }
    }
  },
  {
    "id": 9,
    "label": "Group",
    "description": "Ticket group",
    "field_type": "default_group",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-29T10:17:45+05:30",
    "position": 10,
    "required_for_closure": false,
    "name": "group",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Group",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "Group",
    "column_name": null,
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 10,
    "label": "Agent",
    "description": "Agent",
    "field_type": "default_agent",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-29T10:17:45+05:30",
    "position": 11,
    "required_for_closure": false,
    "name": "agent",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Assigned to",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "Agent",
    "column_name": null,
    "field_options": {
      "meta": {
        "visible_in_approvals_page": true
      }
    }
  },
  {
    "id": 11,
    "label": "Department",
    "description": "Select the department, the ticket belongs to.",
    "field_type": "default_department",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-29T10:17:45+05:30",
    "position": 12,
    "required_for_closure": false,
    "name": "department",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Department",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 3,
        "value": "Customer Support"
      },
      {
        "id": 1,
        "value": "Development"
      },
      {
        "id": 4,
        "value": "Finance"
      },
      {
        "id": 5,
        "value": "HR"
      },
      {
        "id": 7,
        "value": "IT"
      },
      {
        "id": 6,
        "value": "Operations"
      },
      {
        "id": 2,
        "value": "Sales"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "export_label": "Department",
    "column_name": null,
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 13,
    "label": "Category",
    "description": "Ticket category",
    "field_type": "default_category",
    "created_at": "2021-09-28T20:29:21+05:30",
    "updated_at": "2021-09-28T20:29:21+05:30",
    "position": 13,
    "required_for_closure": false,
    "name": "category",
    "default_field": true,
    "required_for_agents": false,
    "customers_can_edit": false,
    "label_for_customers": "Category",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 1,
        "display_id": 58,
        "value": "Hardware",
        "label": "Hardware",
        "nested_options": [
          {
            "id": 2,
            "display_id": 59,
            "value": "Computer",
            "label": "Computer",
            "nested_options": [
              {
                "id": 3,
                "display_id": 60,
                "value": "Mac",
                "label": "Mac",
                "nested_options": []
              },
              {
                "id": 4,
                "display_id": 61,
                "value": "PC",
                "label": "PC",
                "nested_options": []
              }
            ]
          },
          {
            "id": 5,
            "display_id": 62,
            "value": "Printer",
            "label": "Printer",
            "nested_options": []
          },
          {
            "id": 6,
            "display_id": 63,
            "value": "Phone",
            "label": "Phone",
            "nested_options": []
          },
          {
            "id": 7,
            "display_id": 64,
            "value": "Peripherals",
            "label": "Peripherals",
            "nested_options": [
              {
                "id": 8,
                "display_id": 65,
                "value": "Router",
                "label": "Router",
                "nested_options": []
              },
              {
                "id": 9,
                "display_id": 66,
                "value": "Switch",
                "label": "Switch",
                "nested_options": []
              },
              {
                "id": 10,
                "display_id": 67,
                "value": "Access point",
                "label": "Access point",
                "nested_options": []
              }
            ]
          }
        ]
      },
      {
        "id": 11,
        "display_id": 68,
        "value": "Software",
        "label": "Software",
        "nested_options": [
          {
            "id": 12,
            "display_id": 69,
            "value": "MS Office",
            "label": "MS Office",
            "nested_options": []
          },
          {
            "id": 13,
            "display_id": 70,
            "value": "Adobe Reader",
            "label": "Adobe Reader",
            "nested_options": []
          },
          {
            "id": 14,
            "display_id": 71,
            "value": "Windows",
            "label": "Windows",
            "nested_options": []
          },
          {
            "id": 15,
            "display_id": 72,
            "value": "Chrome",
            "label": "Chrome",
            "nested_options": []
          }
        ]
      },
      {
        "id": 16,
        "display_id": 73,
        "value": "Network",
        "label": "Network",
        "nested_options": [
          {
            "id": 17,
            "display_id": 74,
            "value": "Access",
            "label": "Access",
            "nested_options": []
          },
          {
            "id": 18,
            "display_id": 75,
            "value": "Connectivity",
            "label": "Connectivity",
            "nested_options": []
          }
        ]
      },
      {
        "id": 19,
        "display_id": 76,
        "value": "Other",
        "label": "Other",
        "nested_options": []
      }
    ],
    "nested_fields": [
      {
        "name": "sub_category",
        "id": 1,
        "label": "Sub-Category",
        "label_in_portal": "Sub-Category",
        "level": 2,
        "description": "Ticket Sub Category",
        "created_at": "2021-09-28T20:29:21+05:30",
        "updated_at": "2021-09-28T20:29:21+05:30",
        "field_id": 13,
        "export_label": "Sub-Category",
        "column_name": null
      },
      {
        "name": "item_category",
        "id": 2,
        "label": "Item",
        "label_in_portal": "Item",
        "level": 3,
        "description": "Ticket Item",
        "created_at": "2021-09-28T20:29:21+05:30",
        "updated_at": "2021-09-28T20:29:21+05:30",
        "field_id": 13,
        "export_label": "Item",
        "column_name": null
      }
    ],
    "sections": [],
    "export_label": "Category",
    "column_name": null,
    "field_options": null
  },
  {
    "id": 28,
    "label": "Header separator",
    "description": "",
    "field_type": "custom_content",
    "created_at": "2021-09-29T10:20:59+05:30",
    "updated_at": "2021-09-29T10:20:59+05:30",
    "position": 14,
    "required_for_closure": false,
    "name": "header_separator",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "Header separator",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "Header separator",
    "column_name": null,
    "content": "&lt;p&gt;&lt;span style=\"color: rgb(227, 108, 9);\"&gt;&lt;b&gt;CUSTOM FIELDS&lt;/b&gt;&lt;/span&gt;&lt;/p&gt;&lt;hr&gt;\n",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 34,
    "label": "CUST TEXT",
    "description": "",
    "field_type": "custom_text",
    "created_at": "2021-09-29T13:31:04+05:30",
    "updated_at": "2021-09-29T13:31:04+05:30",
    "position": 15,
    "required_for_closure": true,
    "name": "cust_text",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "CUST TEXT",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "CUST TEXT",
    "column_name": "ffs_13",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 35,
    "label": "CUST PARA",
    "description": "",
    "field_type": "custom_paragraph",
    "created_at": "2021-09-29T13:31:04+05:30",
    "updated_at": "2021-09-29T13:31:04+05:30",
    "position": 16,
    "required_for_closure": false,
    "name": "cust_para",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "CUST PARA",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "CUST PARA",
    "column_name": "ff_text02",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 36,
    "label": "CUST CB",
    "description": "",
    "field_type": "custom_checkbox",
    "created_at": "2021-09-29T13:31:06+05:30",
    "updated_at": "2021-09-29T13:31:06+05:30",
    "position": 17,
    "required_for_closure": false,
    "name": "cust_cb",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "CUST CB",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "CUST CB",
    "column_name": "ff_boolean02",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 37,
    "label": "CUST NUMBER",
    "description": "",
    "field_type": "custom_number",
    "created_at": "2021-09-29T13:31:07+05:30",
    "updated_at": "2021-10-07T09:58:17+05:30",
    "position": 18,
    "required_for_closure": true,
    "name": "cust_number",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "CUST NUMBER",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "CUST NUMBER",
    "column_name": "ff_int02",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 38,
    "label": "CUST DECIMAL",
    "description": "",
    "field_type": "custom_decimal",
    "created_at": "2021-09-29T13:31:07+05:30",
    "updated_at": "2021-09-29T13:31:07+05:30",
    "position": 19,
    "required_for_closure": false,
    "name": "cust_decimal",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "CUST DECIMAL",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "CUST DECIMAL",
    "column_name": "ff_decimal02",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 39,
    "label": "CUST DATE ONLY",
    "description": "",
    "field_type": "custom_date",
    "created_at": "2021-09-29T13:31:07+05:30",
    "updated_at": "2021-09-29T13:31:07+05:30",
    "position": 20,
    "required_for_closure": false,
    "name": "cust_date_only",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "CUST DATE ONLY",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "date_only": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "CUST DATE ONLY",
    "column_name": "ff_date03",
    "field_options": {
      "date_only": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 40,
    "label": "CUST DATE TIME",
    "description": "",
    "field_type": "custom_date",
    "created_at": "2021-09-29T13:31:07+05:30",
    "updated_at": "2021-09-29T13:31:07+05:30",
    "position": 21,
    "required_for_closure": false,
    "name": "cust_date_time",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "CUST DATE TIME",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "date_only": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "CUST DATE TIME",
    "column_name": "ff_date04",
    "field_options": {
      "date_only": false,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 30,
    "label": "CUST DEP L1",
    "description": "",
    "field_type": "nested_field",
    "created_at": "2021-09-29T11:21:21+05:30",
    "updated_at": "2021-09-29T13:31:08+05:30",
    "position": 22,
    "required_for_closure": false,
    "name": "cust_dep_l1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "CUST DEP l1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 21,
        "value": "cat 1",
        "display_id": 76,
        "label": "cat 1",
        "nested_options": [
          {
            "id": 22,
            "value": "subcat 1",
            "display_id": 77,
            "label": "subcat 1",
            "nested_options": [
              {
                "id": 23,
                "value": "it 1",
                "display_id": 78,
                "label": "it 1",
                "nested_options": []
              },
              {
                "id": 24,
                "value": "it 2",
                "display_id": 79,
                "label": "it 2",
                "nested_options": []
              }
            ]
          },
          {
            "id": 25,
            "value": "subcat 2",
            "display_id": 80,
            "label": "subcat 2",
            "nested_options": [
              {
                "id": 26,
                "value": "it 1",
                "display_id": 81,
                "label": "it 1",
                "nested_options": []
              },
              {
                "id": 27,
                "value": "it 2",
                "display_id": 82,
                "label": "it 2",
                "nested_options": []
              }
            ]
          },
          {
            "id": 28,
            "value": "subcat 3",
            "display_id": 83,
            "label": "subcat 3",
            "nested_options": []
          }
        ]
      },
      {
        "id": 29,
        "value": "cat 2",
        "display_id": 84,
        "label": "cat 2",
        "nested_options": [
          {
            "id": 30,
            "value": "subcat 1",
            "display_id": 85,
            "label": "subcat 1",
            "nested_options": [
              {
                "id": 31,
                "value": "it 1",
                "display_id": 86,
                "label": "it 1",
                "nested_options": []
              },
              {
                "id": 32,
                "value": "it 2",
                "display_id": 87,
                "label": "it 2",
                "nested_options": []
              }
            ]
          }
        ]
      }
    ],
    "nested_fields": [
      {
        "name": "cust_dep_l2",
        "id": 115,
        "label": "CUST DEP L2",
        "label_in_portal": "CUST DEP L2",
        "level": 2,
        "description": "",
        "created_at": "2021-09-29T11:21:23+05:30",
        "updated_at": "2021-09-29T11:21:23+05:30",
        "field_id": 30,
        "export_label": "CUST DEP L2",
        "column_name": "ffs_10"
      },
      {
        "name": "cust_dep_l3",
        "id": 116,
        "label": "CUST DEP L3",
        "label_in_portal": "CUST DEP L3",
        "level": 3,
        "description": "",
        "created_at": "2021-09-29T11:21:23+05:30",
        "updated_at": "2021-09-29T11:21:23+05:30",
        "field_id": 30,
        "export_label": "CUST DEP L3",
        "column_name": "ffs_11"
      }
    ],
    "sections": [],
    "export_label": "CUST DEP L1",
    "column_name": "ffs_09",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 31,
    "label": "CUST DD 1",
    "description": "",
    "field_type": "custom_dropdown",
    "created_at": "2021-09-29T11:21:23+05:30",
    "updated_at": "2021-09-29T13:31:08+05:30",
    "position": 23,
    "required_for_closure": false,
    "name": "cust_dd_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "CUST DD 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 33,
        "value": "~ Choice 1",
        "display_id": 88,
        "label": "~ Choice 1"
      },
      {
        "id": 34,
        "value": "~ Choice 2",
        "display_id": 89,
        "label": "~ Choice 2"
      },
      {
        "id": 35,
        "value": "~ Choice 3",
        "display_id": 90,
        "label": "~ Choice 3"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "export_label": "CUST DD 1",
    "column_name": "ffs_12",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      },
      "section_present": false
    }
  },
  {
    "id": 32,
    "label": "CUST MULTI DD",
    "description": "",
    "field_type": "custom_multi_select_dropdown",
    "created_at": "2021-09-29T11:21:24+05:30",
    "updated_at": "2021-09-29T13:31:08+05:30",
    "position": 24,
    "required_for_closure": false,
    "name": "msf_cust_multi_dd",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "CUST MULTI DD",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 91,
        "value": "Foo",
        "label": "Foo"
      },
      {
        "id": 92,
        "value": "Bar",
        "label": "Bar"
      },
      {
        "id": 93,
        "value": "Baz",
        "label": "Baz"
      },
      {
        "id": 94,
        "value": "Qux",
        "label": "Qux"
      },
      {
        "id": 95,
        "value": "Quux",
        "label": "Quux"
      },
      {
        "id": 96,
        "value": "Quuz",
        "label": "Quuz"
      },
      {
        "id": 97,
        "value": "Corge",
        "label": "Corge"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "export_label": "CUST MULTI DD",
    "column_name": null,
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 41,
    "label": "CUST SEC PARENT DD 2",
    "description": "",
    "field_type": "custom_dropdown",
    "created_at": "2021-10-01T13:49:27+05:30",
    "updated_at": "2021-10-01T13:54:30+05:30",
    "position": 25,
    "required_for_closure": false,
    "name": "cust_sec_parent_dd_2",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "CUST SEC PARENT DD 2",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 43,
        "value": "First Choice",
        "display_id": 98,
        "label": "First Choice"
      },
      {
        "id": 44,
        "value": "Second Choice",
        "display_id": 99,
        "label": "Second Choice"
      }
    ],
    "nested_fields": [],
    "sections": [
      {
        "id": 3,
        "created_at": "2021-10-01T13:54:32+05:30",
        "updated_at": "2021-10-01T13:54:32+05:30",
        "label": "SEC 4",
        "parent_ticket_field_id": 41,
        "choice_ids": [
          44
        ],
        "ticket_field_ids": [
          53,
          55,
          54
        ]
      },
      {
        "id": 4,
        "created_at": "2021-10-01T13:54:33+05:30",
        "updated_at": "2021-10-01T13:54:33+05:30",
        "label": "SEC 3",
        "parent_ticket_field_id": 41,
        "choice_ids": [
          43
        ],
        "ticket_field_ids": [
          42,
          43,
          44,
          45,
          46,
          47,
          48,
          49,
          50,
          51,
          52
        ]
      }
    ],
    "export_label": "CUST SEC PARENT DD 2",
    "column_name": "ffs_14",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      },
      "section_present": true
    }
  },
  {
    "id": 42,
    "label": "SEC 3 TEXT 1",
    "description": "",
    "field_type": "custom_text",
    "created_at": "2021-10-01T13:54:30+05:30",
    "updated_at": "2021-10-01T13:54:30+05:30",
    "position": 26,
		"required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_3_text_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 TEXT 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 1
      }
    ],
    "export_label": "SEC 3 TEXT 1",
    "column_name": "ffs_15",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 43,
    "label": "SEC 3 PARA 1",
    "description": "",
    "field_type": "custom_paragraph",
    "created_at": "2021-10-01T13:54:30+05:30",
    "updated_at": "2021-10-05T22:45:03+05:30",
    "position": 27,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_3_para_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 PARA 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 2
      }
    ],
    "export_label": "SEC 3 PARA 1",
    "column_name": "ff_text03",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 44,
    "label": "SEC 3 CB 1",
    "description": "",
    "field_type": "custom_checkbox",
    "created_at": "2021-10-01T13:54:30+05:30",
    "updated_at": "2021-10-05T22:45:03+05:30",
    "position": 28,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_3_cb_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 CB 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 3
      }
    ],
    "export_label": "SEC 3 CB 1",
    "column_name": "ff_boolean03",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 45,
    "label": "SEC 3 NUM 1",
    "description": "",
    "field_type": "custom_number",
    "created_at": "2021-10-01T13:54:31+05:30",
    "updated_at": "2021-10-01T17:14:12+05:30",
    "position": 29,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_3_num_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 NUM 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 4
      }
    ],
    "export_label": "SEC 3 NUM 1",
    "column_name": "ff_int03",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 46,
    "label": "SEC 3 DECIMAL 1",
    "description": "",
    "field_type": "custom_decimal",
    "created_at": "2021-10-01T13:54:31+05:30",
    "updated_at": "2021-10-01T13:54:31+05:30",
    "position": 30,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_3_decimal_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 DECIMAL 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 5
      }
    ],
    "export_label": "SEC 3 DECIMAL 1",
    "column_name": "ff_decimal03",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 47,
    "label": "SEC 3 DD 1",
    "description": "",
    "field_type": "custom_dropdown",
    "created_at": "2021-10-01T13:54:31+05:30",
    "updated_at": "2021-10-05T22:45:03+05:30",
    "position": 31,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_3_dd_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 DD 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 45,
        "value": "1 Choice",
        "display_id": 100,
        "label": "1 Choice"
      },
      {
        "id": 46,
        "value": "2 Choice",
        "display_id": 101,
        "label": "2 Choice"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 6
      }
    ],
    "export_label": "SEC 3 DD 1",
    "column_name": "ffs_16",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      },
      "section_present": false
    }
  },
  {
    "id": 48,
    "label": "SEC 3 MULTI DD 1",
    "description": "",
    "field_type": "custom_multi_select_dropdown",
    "created_at": "2021-10-01T13:54:31+05:30",
    "updated_at": "2021-10-01T13:54:31+05:30",
    "position": 32,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "msf_sec_3_multi_dd_1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 MULTI DD 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 102,
        "value": "11 Choice",
        "label": "11 Choice"
      },
      {
        "id": 103,
        "value": "22 Choice",
        "label": "22 Choice"
      },
      {
        "id": 104,
        "value": "33 Choice",
        "label": "33 Choice"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 7
      }
    ],
    "export_label": "SEC 3 MULTI DD 1",
    "column_name": null,
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 49,
    "label": "SEC 3 DATEONLY 1",
    "description": "",
    "field_type": "custom_date",
    "created_at": "2021-10-01T13:54:31+05:30",
    "updated_at": "2021-10-06T19:05:37+05:30",
    "position": 33,
		"required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_3_dateonly_1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 DATEONLY 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "date_only": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 8
      }
    ],
    "export_label": "SEC 3 DATEONLY 1",
    "column_name": "ff_date05",
    "field_options": {
      "date_only": true,
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 50,
    "label": "SEC 3 DATETIME 1",
    "description": "",
    "field_type": "custom_date",
    "created_at": "2021-10-01T13:54:31+05:30",
    "updated_at": "2021-10-06T19:05:37+05:30",
    "position": 34,
		"required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_3_datetime_1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 DATETIME 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "date_only": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 9
      }
    ],
    "export_label": "SEC 3 DATETIME 1",
    "column_name": "ff_date06",
    "field_options": {
      "date_only": false,
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 51,
    "label": "SEC 3 DEP 1 L1",
    "description": "",
    "field_type": "nested_field",
    "created_at": "2021-10-01T13:54:31+05:30",
    "updated_at": "2021-10-05T22:45:03+05:30",
    "position": 35,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_3_dep_1_l1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 DEP 1 L1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 50,
        "value": "category 1",
        "display_id": 105,
        "label": "category 1",
        "nested_options": [
          {
            "id": 51,
            "value": "subcategory 1",
            "display_id": 106,
            "label": "subcategory 1",
            "nested_options": [
              {
                "id": 52,
                "value": "item 1",
                "display_id": 107,
                "label": "item 1",
                "nested_options": []
              },
              {
                "id": 53,
                "value": "item 2",
                "display_id": 108,
                "label": "item 2",
                "nested_options": []
              }
            ]
          },
          {
            "id": 54,
            "value": "subcategory 2",
            "display_id": 109,
            "label": "subcategory 2",
            "nested_options": [
              {
                "id": 55,
                "value": "item 1",
                "display_id": 110,
                "label": "item 1",
                "nested_options": []
              },
              {
                "id": 56,
                "value": "item 2",
                "display_id": 111,
                "label": "item 2",
                "nested_options": []
              }
            ]
          },
          {
            "id": 57,
            "value": "subcategory 3",
            "display_id": 112,
            "label": "subcategory 3",
            "nested_options": []
          }
        ]
      },
      {
        "id": 58,
        "value": "category 2",
        "display_id": 113,
        "label": "category 2",
        "nested_options": [
          {
            "id": 59,
            "value": "subcategory 1",
            "display_id": 114,
            "label": "subcategory 1",
            "nested_options": [
              {
                "id": 60,
                "value": "item 1",
                "display_id": 115,
                "label": "item 1",
                "nested_options": []
              },
              {
                "id": 61,
                "value": "item 2",
                "display_id": 116,
                "label": "item 2",
                "nested_options": []
              }
            ]
          }
        ]
      }
    ],
    "nested_fields": [
      {
        "name": "sec_3_dep_1_l2",
        "id": 7,
        "label": "SEC 3 DEP 1 L2",
        "label_in_portal": "SEC 3 DEP 1 L2",
        "level": 2,
        "description": "",
        "created_at": "2021-10-01T13:54:32+05:30",
        "updated_at": "2021-10-01T13:54:32+05:30",
        "field_id": 51,
        "export_label": "SEC 3 DEP 1 L2",
        "column_name": "ffs_18"
      },
      {
        "name": "sec_3_dep_1_l3",
        "id": 8,
        "label": "SEC 3 DEP 1 L3",
        "label_in_portal": "SEC 3 DEP 1 L3",
        "level": 3,
        "description": "",
        "created_at": "2021-10-01T13:54:32+05:30",
        "updated_at": "2021-10-01T13:54:32+05:30",
        "field_id": 51,
        "export_label": "SEC 3 DEP 1 L3",
        "column_name": "ffs_19"
      }
    ],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 10
      }
    ],
    "export_label": "SEC 3 DEP 1 L1",
    "column_name": "ffs_17",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 52,
    "label": "SEC 3 SEP 1",
    "description": "",
    "field_type": "custom_content",
    "created_at": "2021-10-01T13:54:32+05:30",
    "updated_at": "2021-10-01T13:54:32+05:30",
    "position": 36,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_3_sep_1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 3 SEP 1",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 4,
        "position": 11
      }
    ],
    "export_label": "SEC 3 SEP 1",
    "column_name": null,
    "content": "&lt;p&gt;&lt;/p&gt;&lt;hr&gt;&lt;span style=\"color: rgb(149, 55, 52);\"&gt;&lt;b&gt;&amp;gt;&amp;gt;&amp;gt;&amp;gt;&amp;gt;&amp;gt;&amp;gt; END OF SECTION 3 &amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;&lt;/b&gt;&lt;br&gt;&lt;/span&gt;&lt;hr&gt;&lt;span style=\"color: rgb(149, 55, 52);\"&gt;&lt;br&gt;\n&lt;/span&gt;&lt;p&gt;&lt;br&gt;&lt;/p&gt;",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 53,
    "label": "SEC 4 PARA 1",
    "description": "",
    "field_type": "custom_paragraph",
    "created_at": "2021-10-01T13:54:32+05:30",
    "updated_at": "2021-10-05T22:45:03+05:30",
    "position": 37,
		"required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_4_para_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 4 PARA 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 3,
        "position": 1
      }
    ],
    "export_label": "SEC 4 PARA 1",
    "column_name": "ff_text04",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 55,
    "label": "SEC 4 DATETIME",
    "description": "",
    "field_type": "custom_date",
    "created_at": "2021-10-06T19:05:37+05:30",
    "updated_at": "2021-10-06T19:05:37+05:30",
    "position": 38,
		"required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_4_datetime",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 4 DATETIME",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "date_only": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 3,
        "position": 2
      }
    ],
    "export_label": "SEC 4 DATETIME",
    "column_name": "ff_date07",
    "field_options": {
      "date_only": false,
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 54,
    "label": "SEC 4 SEP 1",
    "description": "",
    "field_type": "custom_content",
    "created_at": "2021-10-01T13:54:32+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 39,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_4_sep_1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 4 SEP 1",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 3,
        "position": 3
      }
    ],
    "export_label": "SEC 4 SEP 1",
    "column_name": null,
    "content": "&lt;hr&gt;&lt;b style=\"color: rgb(0, 0, 255);\"&gt;~~~~~~ END OF SECTION 4&lt;br&gt;\n&lt;/b&gt;&lt;hr&gt;",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 14,
    "label": "CUST SEC PARENT DD",
    "description": "",
    "field_type": "custom_dropdown",
    "created_at": "2021-09-28T20:37:55+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 40,
    "required_for_closure": false,
    "name": "cust_sec_parent_dd",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "CUST SEC PARENT DD",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 3,
        "value": "First Choice",
        "display_id": 58,
        "label": "First Choice"
      },
      {
        "id": 4,
        "value": "Second Choice",
        "display_id": 59,
        "label": "Second Choice"
      }
    ],
    "nested_fields": [],
    "sections": [
      {
        "id": 1,
        "created_at": "2021-09-28T20:41:57+05:30",
        "updated_at": "2021-09-28T20:41:57+05:30",
        "label": "SEC 2",
        "parent_ticket_field_id": 14,
        "choice_ids": [
          4
        ],
        "ticket_field_ids": [
          27,
          56,
          29
        ]
      },
      {
        "id": 2,
        "created_at": "2021-09-28T20:41:57+05:30",
        "updated_at": "2021-09-28T20:41:57+05:30",
        "label": "SEC 1",
        "parent_ticket_field_id": 14,
        "choice_ids": [
          3
        ],
        "ticket_field_ids": [
          15,
          16,
          17,
          18,
          19,
          20,
          21,
          22,
          23,
          24,
          25,
          26
        ]
      }
    ],
    "export_label": "CUST SEC PARENT DD",
    "column_name": "ffs_01",
    "field_options": {
      "meta": {
        "visible_in_approvals_page": false
      },
      "section_present": true
    }
  },
  {
    "id": 15,
    "label": "SEC 1 TEXT 1",
    "description": "",
    "field_type": "custom_text",
    "created_at": "2021-09-28T20:41:54+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 41,
    "required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_1_text_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 TEXT 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 1
      }
    ],
    "export_label": "SEC 1 TEXT 1",
    "column_name": "ffs_02",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 16,
    "label": "SEC 1 TEXT 2",
    "description": "",
    "field_type": "custom_text",
    "created_at": "2021-09-28T20:41:55+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 42,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_1_text_2",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 TEXT 2",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 2
      }
    ],
    "export_label": "SEC 1 TEXT 2",
    "column_name": "ffs_03",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 17,
    "label": "SEC 1 PARA",
    "description": "",
    "field_type": "custom_paragraph",
    "created_at": "2021-09-28T20:41:55+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 43,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_1_para",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 PARA",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 3
      }
    ],
    "export_label": "SEC 1 PARA",
    "column_name": "ff_text01",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 18,
    "label": "SEC 1 CHECKBOX",
    "description": "",
    "field_type": "custom_checkbox",
    "created_at": "2021-09-28T20:41:55+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 44,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_1_checkbox",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 CHECKBOX",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 4
      }
    ],
    "export_label": "SEC 1 CHECKBOX",
    "column_name": "ff_boolean01",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 19,
    "label": "SEC 1 NUM",
    "description": "",
    "field_type": "custom_number",
    "created_at": "2021-09-28T20:41:55+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 45,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_1_num",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 NUM",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 5
      }
    ],
    "export_label": "SEC 1 NUM",
    "column_name": "ff_int01",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 20,
    "label": "SEC 1 DD",
    "description": "",
    "field_type": "custom_dropdown",
    "created_at": "2021-09-28T20:41:55+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 46,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_1_dd",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 DD",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 5,
        "value": "First Choice",
        "display_id": 60,
        "label": "First Choice"
      },
      {
        "id": 6,
        "value": "Second Choice",
        "display_id": 61,
        "label": "Second Choice"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 6
      }
    ],
    "export_label": "SEC 1 DD",
    "column_name": "ffs_04",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      },
      "section_present": false
    }
  },
  {
    "id": 21,
    "label": "SEC 1 MULTI DD",
    "description": "",
    "field_type": "custom_multi_select_dropdown",
    "created_at": "2021-09-28T20:41:55+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 47,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "msf_sec_1_multi_dd",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 MULTI DD",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 62,
        "value": "First Choice",
        "label": "First Choice"
      },
      {
        "id": 63,
        "value": "Second Choice",
        "label": "Second Choice"
      }
    ],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 7
      }
    ],
    "export_label": "SEC 1 MULTI DD",
    "column_name": null,
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 22,
    "label": "SEC 1 DATETIME",
    "description": "",
    "field_type": "custom_date",
    "created_at": "2021-09-28T20:41:56+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 48,
		"required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_1_datetime",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 DATETIME",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "date_only": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 8
      }
    ],
    "export_label": "SEC 1 DATETIME",
    "column_name": "ff_date01",
    "field_options": {
      "date_only": false,
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 23,
    "label": "SEC 1 DATE ONLY",
    "description": "",
    "field_type": "custom_date",
    "created_at": "2021-09-28T20:41:56+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 49,
		"required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_1_date_only",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 DATE ONLY",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "date_only": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 9
      }
    ],
    "export_label": "SEC 1 DATE ONLY",
    "column_name": "ff_date02",
    "field_options": {
      "date_only": true,
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 24,
    "label": "SEC 1 DECIMAL",
    "description": "",
    "field_type": "custom_decimal",
    "created_at": "2021-09-28T20:41:56+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 50,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_1_decimal",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 DECIMAL",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 10
      }
    ],
    "export_label": "SEC 1 DECIMAL",
    "column_name": "ff_decimal01",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 25,
    "label": "SEC 1 DEP L1",
    "description": "",
    "field_type": "nested_field",
    "created_at": "2021-09-28T20:41:56+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 51,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_1_dep_l1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 1 DEP L1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [
      {
        "id": 9,
        "value": "category 1",
        "display_id": 64,
        "label": "category 1",
        "nested_options": [
          {
            "id": 10,
            "value": "subcategory 1",
            "display_id": 65,
            "label": "subcategory 1",
            "nested_options": [
              {
                "id": 11,
                "value": "item 1",
                "display_id": 66,
                "label": "item 1",
                "nested_options": []
              },
              {
                "id": 12,
                "value": "item 2",
                "display_id": 67,
                "label": "item 2",
                "nested_options": []
              }
            ]
          },
          {
            "id": 13,
            "value": "subcategory 2",
            "display_id": 68,
            "label": "subcategory 2",
            "nested_options": [
              {
                "id": 14,
                "value": "item 1",
                "display_id": 69,
                "label": "item 1",
                "nested_options": []
              },
              {
                "id": 15,
                "value": "item 2",
                "display_id": 70,
                "label": "item 2",
                "nested_options": []
              }
            ]
          },
          {
            "id": 16,
            "value": "subcategory 3",
            "display_id": 71,
            "label": "subcategory 3",
            "nested_options": []
          }
        ]
      },
      {
        "id": 17,
        "value": "category 2",
        "display_id": 72,
        "label": "category 2",
        "nested_options": [
          {
            "id": 18,
            "value": "subcategory 1",
            "display_id": 73,
            "label": "subcategory 1",
            "nested_options": [
              {
                "id": 19,
                "value": "item 1",
                "display_id": 74,
                "label": "item 1",
                "nested_options": []
              },
              {
                "id": 20,
                "value": "item 2",
                "display_id": 75,
                "label": "item 2",
                "nested_options": []
              }
            ]
          }
        ]
      }
    ],
    "nested_fields": [
      {
        "name": "sec_1_dep_l2",
        "id": 3,
        "label": "SEC 1 DEP L2",
        "label_in_portal": "SEC 1 DEP L2",
        "level": 2,
        "description": "",
        "created_at": "2021-09-28T20:41:57+05:30",
        "updated_at": "2021-09-28T20:41:57+05:30",
        "field_id": 25,
        "export_label": "SEC 1 DEP L2",
        "column_name": "ffs_06"
      },
      {
        "name": "sec_1_dep_l3",
        "id": 4,
        "label": "SEC 1 DEP L3",
        "label_in_portal": "SEC 1 DEP L3",
        "level": 3,
        "description": "",
        "created_at": "2021-09-28T20:41:57+05:30",
        "updated_at": "2021-09-28T20:41:57+05:30",
        "field_id": 25,
        "export_label": "SEC 1 DEP L3",
        "column_name": "ffs_07"
      }
    ],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 11
      }
    ],
    "export_label": "SEC 1 DEP L1",
    "column_name": "ffs_05",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 26,
    "label": "SEC 1 SEP",
    "description": "",
    "field_type": "custom_content",
    "created_at": "2021-09-28T20:41:57+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 52,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sep",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEP",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 2,
        "position": 12
      }
    ],
    "export_label": "SEC 1 SEP",
    "column_name": null,
    "content": "&lt;p&gt;&lt;/p&gt;&lt;hr&gt;&lt;span style=\"color: rgb(0, 128, 128);\"&gt;&lt;b&gt;****&lt;span style=\"\"&gt;****&lt;/span&gt;&lt;span style=\"\"&gt;****&lt;/span&gt;&lt;span style=\"\"&gt;**** &amp;gt;&amp;gt;&amp;gt;&amp;gt;&amp;gt; END OF SECTION 1 &amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;nbsp;&lt;/span&gt;&lt;span style=\"\"&gt;****&lt;/span&gt;&lt;span style=\"\"&gt;****&lt;/span&gt;&lt;span style=\"\"&gt;****&lt;/span&gt;&lt;span style=\"\"&gt;****&lt;/span&gt;&lt;/b&gt;&lt;/span&gt;&lt;hr&gt;\n",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 27,
    "label": "SEC 2 TEXT 1",
    "description": "",
    "field_type": "custom_text",
    "created_at": "2021-09-28T20:41:57+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 53,
		"required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_2_text_1",
    "default_field": false,
    "required_for_agents": true,
    "customers_can_edit": true,
    "label_for_customers": "SEC 2 TEXT 1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 1,
        "position": 1
      }
    ],
    "export_label": "SEC 2 TEXT 1",
    "column_name": "ffs_08",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 56,
    "label": "SEC 2 DATETIME",
    "description": "",
    "field_type": "custom_date",
    "created_at": "2021-10-06T19:05:38+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 54,
		"required_for_closure": true,
		"belongs_to_section": true,
    "name": "sec_2_datetime",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 2 DATETIME",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": true,
    "date_only": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 1,
        "position": 2
      }
    ],
    "export_label": "SEC 2 DATETIME",
    "column_name": "ff_date08",
    "field_options": {
      "date_only": false,
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 29,
    "label": "SEC 2 SEP",
    "description": "",
    "field_type": "custom_content",
    "created_at": "2021-09-29T10:37:48+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 55,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "sec_2_sep",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "SEC 2 SEP",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "section_mappings": [
      {
        "section_id": 1,
        "position": 3
      }
    ],
    "export_label": "SEC 2 SEP",
    "column_name": null,
    "field_options": {
      "content_details": "&lt;hr&gt;&lt;b&gt;&lt;span style=\"color: rgb(51, 102, 255);\"&gt;*************&amp;gt;&amp;gt;&amp;gt;&amp;gt;&amp;gt;&amp;gt;| - END OF SECTION 2 - |&amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;**************&lt;/span&gt;&lt;/b&gt;&lt;br&gt;&lt;hr&gt;\n",
      "visible_to_agents": true,
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 33,
    "label": "FOOTER SEP",
    "description": "",
    "field_type": "custom_content",
    "created_at": "2021-09-29T11:21:27+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 56,
    "required_for_closure": false,
    "name": "footer_sep",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "FOOTER SEP",
    "required_for_customers": false,
    "displayed_to_customers": false,
    "displayed_to_agents": true,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "FOOTER SEP",
    "column_name": null,
    "field_options": {
      "content_details": "&lt;p&gt;&lt;/p&gt;&lt;hr&gt;\n",
      "visible_to_agents": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 64,
    "label": "Hidden for Agents",
    "description": "",
    "field_type": "custom_content",
    "created_at": "2021-09-29T10:37:48+05:30",
    "updated_at": "2021-10-06T19:05:38+05:30",
    "position": 55,
		"required_for_closure": false,
		"belongs_to_section": true,
    "name": "hidden_for_agents",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "Hidden for Agents",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "displayed_to_agents": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "Hidden for Agents",
    "column_name": null,
    "content": "&lt;hr&gt;&lt;b&gt;&lt;span style=\"color: rgb(51, 102, 255);\"&gt;*************&amp;gt;&amp;gt;&amp;gt;&amp;gt;&amp;gt;&amp;gt;| - Hidden for Agents - |&amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;&amp;lt;**************&lt;/span&gt;&lt;/b&gt;&lt;br&gt;&lt;hr&gt;\n",
    "field_options": {
      "section": true,
      "meta": {
        "visible_in_approvals_page": false
      }
    }
  },
  {
    "id": 67,
    "label": "custom lookup depts",
    "description": "",
    "field_type": "custom_lookup",
    "created_at": "2022-03-04T14:33:38+05:30",
    "updated_at": "2022-03-21T17:03:20+05:30",
    "position": 18,
    "required_for_closure": false,
    "name": "lf_custom_lookup_depts",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "custom lookup depts",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "custom lookup depts",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": {
      "data_source": 6,
      "link": "/lookup_choices?field_name=lf_custom_lookup_depts_1&module=ticket"
    }
  },
  {
    "id": 68,
    "label": "cusom lookup multi depts",
    "description": "",
    "field_type": "custom_multi_lookup",
    "created_at": "2022-03-05T20:37:54+05:30",
    "updated_at": "2022-03-21T17:03:21+05:30",
    "position": 22,
    "required_for_closure": false,
    "name": "msf_cus_luk_multi_depts",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "cusom lookup multi depts",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "cusom lookup multi depts",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": {
      "data_source": 6,
      "link": "/lookup_choices?field_name=msf_cus_luk_multi_depts_1&module=ticket"
    }
  },
  {
    "id": 916,
    "label": "department custom lookup",
    "description": "",
    "field_type": "custom_lookup",
    "created_at": "2022-05-27T23:01:12+05:30",
    "updated_at": "2022-05-27T23:01:12+05:30",
    "position": 16,
    "required_for_closure": false,
    "name": "lf_department_custom_lookup",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "department custom lookup",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "department custom lookup",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": {
        "data_source": 6,
        "link": "/lookup_choices?field_name=lf_department_custom_lookup_1&module=ticket"
    }
  },
  {
    "id": 918,
    "label": "department custom multi lookup",
    "description": "",
    "field_type": "custom_multi_lookup",
    "created_at": "2022-05-27T23:01:12+05:30",
    "updated_at": "2022-05-27T23:01:12+05:30",
    "position": 18,
    "required_for_closure": false,
    "name": "msf_lf_department_custom_multi_lookup",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "department custom multi lookup",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "department custom multi lookup",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": {
        "data_source": 6,
        "link": "/lookup_choices?field_name=msf_lf_department_custom_multi_lookup_1&module=ticket"
    }
  },
  {
    "id": 920,
    "label": "Single BO Set1",
    "description": "",
    "field_type": "custom_lookup",
    "created_at": "2022-05-27T23:01:12+05:30",
    "updated_at": "2022-05-27T23:01:12+05:30",
    "position": 57,
    "required_for_closure": false,
    "name": "lf_single_bo_set1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "Single BO Set1",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 2,
    "export_label": "Single BO Set1",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": {
        "data_source": "bo_773",
        "bo_id": 773,
        "condition_fields": [],
        "link": "/lookup_choices?field_name=lf_single_bo_set1&module=ticket"
    },
    "deleted": false
  },
  {
    "id": 9210,
    "label": "Multi BO lazy pagination",
    "description": "",
    "field_type": "custom_multi_lookup",
    "created_at": "2022-05-27T23:01:12+05:30",
    "updated_at": "2022-05-27T23:01:12+05:30",
    "position": 58,
    "required_for_closure": false,
    "name": "lf_multi_bo_set1",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "Multi BO lazy pagination",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "workspace_id": 2,
    "export_label": "Multi BO lazy pagination",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": {
        "data_source": "bo_773",
        "bo_id": 773,
        "condition_fields": [],
        "link": "/lookup_choices?field_name=lf_multi_bo_set1&module=ticket"
    },
    "deleted": false
  },
  {
    "id": 915,
    "label": "location lookup field",
    "description": "",
    "field_type": "custom_dropdown",
    "created_at": "2022-05-27T23:01:12+05:30",
    "updated_at": "2022-05-27T23:01:12+05:30",
    "position": 15,
    "required_for_closure": false,
    "name": "lf_location_lookup",
    "default_field": false,
    "required_for_agents": false,
    "customers_can_edit": true,
    "label_for_customers": "location lookup field",
    "required_for_customers": false,
    "displayed_to_customers": true,
    "belongs_to_section": false,
    "choices": [],
    "nested_fields": [],
    "sections": [],
    "export_label": "location lookup field",
    "content": null,
    "displayed_to_agents": true,
    "lookup_config": {
        "data_source": 1,
        "link": "/lookup_choices?field_name=lf_location_lookup_1&module=ticket"
    }
  }
]

const suggestedFields = {
	"show_predicted": true,
	"fields": {
			"urgency": "2",
			"impact": "2"
	}
}

const workspaceField = {
  "id": 123,
  "label": "Workspace",
  "description": "Default Workspace",
  "field_type": "default_workspace",
  "created_at": "2025-02-11T11:42:02+05:30",
  "updated_at": "2025-02-12T11:22:59+05:30",
  "position": 0,
  "required_for_closure": true,
  "workspace_id": 1,
  "name": "workspace_id",
  "default_field": true,
  "required_for_agents": true,
  "customers_can_edit": true,
  "label_for_customers": "Issue related to",
  "required_for_customers": true,
  "displayed_to_customers": true,
  "belongs_to_section": false,
  "choices": [
      {
          "name": "Global",
          "description": null,
          "primary": false,
          "preferences": {},
          "created_at": "2025-02-11T11:41:58+05:30",
          "restricted": false,
          "api_name": "global",
          "id": 1,
          "workspace_logo": null,
          "agent_ids": [
              1
          ],
          "state": "active",
          "template_type": "global",
          "deletable_workspace": false,
          "publishable_workspace": false,
          "business_workspace": false
      },
      {
          "name": "IT",
          "description": null,
          "primary": true,
          "preferences": {},
          "created_at": "2025-02-11T11:42:04+05:30",
          "restricted": false,
          "api_name": "it:it",
          "id": 2,
          "workspace_logo": null,
          "agent_ids": [
              1
          ],
          "state": "active",
          "template_type": "it",
          "deletable_workspace": true,
          "publishable_workspace": true,
          "business_workspace": false
      },
      {
          "name": "Finance",
          "description": null,
          "primary": false,
          "preferences": {
              "logo_id": 1,
              "logo_icon": "ws-icon-4"
          },
          "created_at": "2025-02-17T09:41:54+05:30",
          "restricted": false,
          "api_name": "finance__1",
          "id": 7,
          "workspace_logo": null,
          "agent_ids": [
              1
          ],
          "state": "draft",
          "template_type": "finance",
          "deletable_workspace": true,
          "publishable_workspace": true,
          "business_workspace": true
      }
  ],
  "nested_fields": [],
  "sections": [],
  "export_label": "Workspace",
  "content": null,
  "displayed_to_agents": true,
  "lookup_config": null,
  "deleted": false
}

export { suggestedFields, workspaceField };
