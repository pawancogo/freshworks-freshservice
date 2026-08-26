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
		"required_for_agents": false,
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
		"required_for_agents": false,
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
		"required_for_agents": false,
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
		"required_for_agents": false,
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
		"required_for_agents": false,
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
	}
]
