const fetchFieldsResponse = {
	"tfs_enabled": true,
	"fields": [
			{
					"id": "group_id",
					"name": "Group",
					"checked": true,
					"disabled": false,
					"message": "",
					"label": "Group",
					"default_field": true,
					"training_status": null
			},
			{
					"id": "category",
					"name": "Category",
					"checked": false,
					"disabled": false,
					"message": "",
					"label": "Category",
					"default_field": true,
					"training_status": null
			},
			{
					"id": "sub_category",
					"name": "Sub-Category",
					"checked": true,
					"disabled": false,
					"message": "",
					"label": "Sub-Category",
					"default_field": true,
					"training_status": null
			},
			{
					"id": "item_category",
					"name": "Item",
					"checked": true,
					"disabled": false,
					"message": "",
					"label": "Item",
					"default_field": true,
					"training_status": null
			},
			{
					"id": "urgency",
					"name": "Urgency",
					"checked": true,
					"disabled": false,
					"message": "",
					"label": "Urgency",
					"default_field": true,
					"training_status": null
			},
			{
					"id": "priority",
					"name": "Priority",
					"checked": true,
					"disabled": true,
					"message": "Priority Matrix is turned on. Ticket's priority will be set by the Priority Matrix",
					"label": "Priority",
					"default_field": true,
					"training_status": null
			},
			{
					"id": "impact",
					"name": "Impact",
					"checked": false,
					"disabled": false,
					"message": "Impact of the associated asset(s) will be carried forward to the Ticket",
					"label": "Impact",
					"default_field": true,
					"training_status": null
			},
			{
					"id": "custom_dropdown_1",
					"name": "custom_dropdown_1",
					"checked": false,
					"disabled": false,
					"message": "",
					"label": "custom_dropdown_1",
					"default_field": false,
					"training_status": null
			},
			{
					"id": "custom_city",
					"name": "custom_city",
					"checked": false,
					"disabled": false,
					"message": "",
					"label": "custom_city",
					"default_field": false,
					"training_status": null
			},
			{
					"id": "custom_country",
					"name": "custom_country",
					"checked": false,
					"disabled": false,
					"message": "",
					"label": "custom_country",
					"default_field": false,
					"training_status": null
			}
	],
	"custom_fields_limit": 25
}

const ticketFormFields = {
	"ticket_fields": [
			{
					"id": 14,
					"label": "Workspace",
					"description": "Default Workspace",
					"field_type": "default_workspace",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-09-25T17:01:45+05:30",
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
									"name": "IT",
									"description": null,
									"primary": true,
									"preferences": {},
									"created_at": "2024-08-02T15:48:28+05:30",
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
									"name": "Global",
									"description": null,
									"primary": false,
									"preferences": {},
									"created_at": "2024-08-02T15:48:24+05:30",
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
									"name": "HR",
									"description": "",
									"primary": false,
									"preferences": {
											"logo_id": 1,
											"logo_icon": "ws-icon-7"
									},
									"created_at": "2024-09-25T16:59:47+05:30",
									"restricted": false,
									"api_name": "hr",
									"id": 3,
									"workspace_logo": null,
									"agent_ids": [
											1
									],
									"state": "active",
									"template_type": "hr",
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
			},
			{
					"id": 1,
					"label": "Requester",
					"description": "Ticket requester",
					"field_type": "default_requester",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-08-02T15:48:27+05:30",
					"position": 1,
					"required_for_closure": false,
					"workspace_id": 1,
					"name": "requester",
					"default_field": true,
					"required_for_agents": true,
					"customers_can_edit": true,
					"label_for_customers": "Requester",
					"required_for_customers": true,
					"displayed_to_customers": true,
					"belongs_to_section": false,
					"portal_cc": false,
					"portalcc_to": "company",
					"choices": [],
					"nested_fields": [],
					"sections": [],
					"export_label": "Requester",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 18,
					"label": "Major incident type",
					"description": null,
					"field_type": "custom_dropdown",
					"created_at": "2024-08-02T15:48:47+05:30",
					"updated_at": "2024-08-02T15:48:47+05:30",
					"position": 1,
					"required_for_closure": false,
					"workspace_id": 2,
					"name": "major_incident_type",
					"default_field": false,
					"required_for_agents": false,
					"customers_can_edit": false,
					"label_for_customers": "Major incident type",
					"required_for_customers": false,
					"displayed_to_customers": false,
					"belongs_to_section": true,
					"choices": [
							{
									"id": 8,
									"value": "Full outage",
									"display_id": 8,
									"label": "Full outage"
							},
							{
									"id": 9,
									"value": "Partial outage",
									"display_id": 9,
									"label": "Partial outage"
							},
							{
									"id": 10,
									"value": "Performance degradation",
									"display_id": 10,
									"label": "Performance degradation"
							}
					],
					"nested_fields": [],
					"sections": [],
					"export_label": "Major incident type",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 19,
					"label": "Business impact",
					"description": null,
					"field_type": "custom_paragraph",
					"created_at": "2024-08-02T15:48:47+05:30",
					"updated_at": "2024-08-02T15:48:47+05:30",
					"position": 1,
					"required_for_closure": false,
					"workspace_id": 2,
					"name": "business_impact",
					"default_field": false,
					"required_for_agents": false,
					"customers_can_edit": false,
					"label_for_customers": "Business impact",
					"required_for_customers": false,
					"displayed_to_customers": false,
					"belongs_to_section": true,
					"choices": [],
					"nested_fields": [],
					"sections": [],
					"export_label": "Business impact",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"field_options": {
							"mini_para_field": false
					},
					"deleted": false
			},
			{
					"id": 2,
					"label": "Subject",
					"description": "Ticket subject",
					"field_type": "default_subject",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-08-02T15:48:27+05:30",
					"position": 2,
					"required_for_closure": false,
					"workspace_id": 1,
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
					"export_label": "Subject",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 20,
					"label": "Impacted locations",
					"description": null,
					"field_type": "custom_text",
					"created_at": "2024-08-02T15:48:47+05:30",
					"updated_at": "2024-08-02T15:48:47+05:30",
					"position": 2,
					"required_for_closure": false,
					"workspace_id": 2,
					"name": "impacted_locations",
					"default_field": false,
					"required_for_agents": false,
					"customers_can_edit": false,
					"label_for_customers": "Impacted locations",
					"required_for_customers": false,
					"displayed_to_customers": false,
					"belongs_to_section": true,
					"choices": [],
					"nested_fields": [],
					"sections": [],
					"export_label": "Impacted locations",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 3,
					"label": "Source",
					"description": "Ticket source",
					"field_type": "default_source",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-08-02T15:48:27+05:30",
					"position": 3,
					"required_for_closure": false,
					"workspace_id": 1,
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
									"id": 11,
									"value": "Chatbot",
									"visible": false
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
									"value": "Alerts",
									"visible": false
							},
							{
									"id": 15,
									"value": "MS Teams",
									"visible": true
							},
							{
									"id": 18,
									"value": "Employee Offboarding",
									"visible": true
							}
					],
					"nested_fields": [],
					"sections": [],
					"export_label": "Source",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 13,
					"label": "Type",
					"description": "Ticket type",
					"field_type": "default_ticket_type",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 4,
					"required_for_closure": false,
					"workspace_id": 1,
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
									"id": 1,
									"value": "Incident"
							},
							{
									"id": 2,
									"value": "Service Request"
							},
							{
									"id": 7,
									"value": "Major Incident"
							}
					],
					"nested_fields": [],
					"sections": [
							{
									"id": 1,
									"created_at": "2024-08-02T15:48:47+05:30",
									"updated_at": "2024-08-02T15:48:47+05:30",
									"label": "Major incident default fields",
									"choice_ids": [
											7
									],
									"ticket_field_ids": [
											18,
											19,
											20,
											21
									]
							}
					],
					"export_label": "Type",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 21,
					"label": "No. of customers impacted",
					"description": null,
					"field_type": "custom_text",
					"created_at": "2024-08-02T15:48:47+05:30",
					"updated_at": "2024-08-02T15:48:47+05:30",
					"position": 3,
					"required_for_closure": false,
					"workspace_id": 2,
					"name": "no_of_customers_impacted",
					"default_field": false,
					"required_for_agents": false,
					"customers_can_edit": false,
					"label_for_customers": "No. of customers impacted",
					"required_for_customers": false,
					"displayed_to_customers": false,
					"belongs_to_section": true,
					"choices": [],
					"nested_fields": [],
					"sections": [],
					"export_label": "No. of customers impacted",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 4,
					"label": "Status",
					"description": "Ticket status",
					"field_type": "default_status",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 5,
					"required_for_closure": false,
					"workspace_id": 1,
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
					"export_label": "Status",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 5,
					"label": "Urgency",
					"description": "Ticket urgency",
					"field_type": "default_urgency",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 6,
					"required_for_closure": false,
					"workspace_id": 1,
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
					"export_label": "Urgency",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 6,
					"label": "Impact",
					"description": "Ticket impact",
					"field_type": "default_impact",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 7,
					"required_for_closure": false,
					"workspace_id": 1,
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
					"export_label": "Impact",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 7,
					"label": "Priority",
					"description": "Ticket priority",
					"field_type": "default_priority",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 8,
					"required_for_closure": false,
					"workspace_id": 1,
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
					"export_label": "Priority",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 8,
					"label": "Group",
					"description": "Ticket group",
					"field_type": "default_group",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 9,
					"required_for_closure": false,
					"workspace_id": 1,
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
					"export_label": "Group",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 9,
					"label": "Agent",
					"description": "Agent",
					"field_type": "default_agent",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 10,
					"required_for_closure": false,
					"workspace_id": 1,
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
					"export_label": "Agent",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 10,
					"label": "Department",
					"description": "Select the department, the ticket belongs to.",
					"field_type": "default_department",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 11,
					"required_for_closure": false,
					"workspace_id": 1,
					"name": "department",
					"default_field": true,
					"required_for_agents": false,
					"customers_can_edit": false,
					"label_for_customers": "Department",
					"required_for_customers": false,
					"displayed_to_customers": false,
					"belongs_to_section": false,
					"choices": [],
					"nested_fields": [],
					"sections": [],
					"export_label": "Department",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 11,
					"label": "Description",
					"description": "Ticket description",
					"field_type": "default_description",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 12,
					"required_for_closure": false,
					"workspace_id": 1,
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
					"export_label": "Description",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 12,
					"label": "Category",
					"description": "Ticket category",
					"field_type": "default_category",
					"created_at": "2024-08-02T15:48:27+05:30",
					"updated_at": "2024-11-04T20:23:54+05:30",
					"position": 13,
					"required_for_closure": false,
					"workspace_id": 1,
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
									"id": 1,
									"display_id": 1,
									"value": "Hardware",
									"label": "Hardware",
									"nested_options": [
											{
													"id": 2,
													"display_id": 2,
													"value": "Computer",
													"label": "Computer",
													"nested_options": [
															{
																	"id": 3,
																	"display_id": 3,
																	"value": "Mac",
																	"label": "Mac",
																	"nested_options": []
															},
															{
																	"id": 4,
																	"display_id": 4,
																	"value": "PC",
																	"label": "PC",
																	"nested_options": []
															}
													]
											},
											{
													"id": 5,
													"display_id": 5,
													"value": "Printer",
													"label": "Printer",
													"nested_options": []
											},
											{
													"id": 6,
													"display_id": 6,
													"value": "Phone",
													"label": "Phone",
													"nested_options": []
											},
											{
													"id": 7,
													"display_id": 7,
													"value": "Peripherals",
													"label": "Peripherals",
													"nested_options": [
															{
																	"id": 8,
																	"display_id": 8,
																	"value": "Router",
																	"label": "Router",
																	"nested_options": []
															},
															{
																	"id": 9,
																	"display_id": 9,
																	"value": "Switch",
																	"label": "Switch",
																	"nested_options": []
															},
															{
																	"id": 10,
																	"display_id": 10,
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
									"display_id": 11,
									"value": "Software",
									"label": "Software",
									"nested_options": [
											{
													"id": 12,
													"display_id": 12,
													"value": "MS Office",
													"label": "MS Office",
													"nested_options": []
											},
											{
													"id": 13,
													"display_id": 13,
													"value": "Adobe Reader",
													"label": "Adobe Reader",
													"nested_options": []
											},
											{
													"id": 14,
													"display_id": 14,
													"value": "Windows",
													"label": "Windows",
													"nested_options": []
											},
											{
													"id": 15,
													"display_id": 15,
													"value": "Chrome",
													"label": "Chrome",
													"nested_options": []
											}
									]
							},
							{
									"id": 16,
									"display_id": 16,
									"value": "Network",
									"label": "Network",
									"nested_options": [
											{
													"id": 17,
													"display_id": 17,
													"value": "Access",
													"label": "Access",
													"nested_options": []
											},
											{
													"id": 18,
													"display_id": 18,
													"value": "Connectivity",
													"label": "Connectivity",
													"nested_options": []
											}
									]
							},
							{
									"id": 19,
									"display_id": 19,
									"value": "Office Applications",
									"label": "Office Applications",
									"nested_options": [
											{
													"id": 20,
													"display_id": 20,
													"value": "HR",
													"label": "HR",
													"nested_options": [
															{
																	"id": 21,
																	"display_id": 21,
																	"value": "Oracle",
																	"label": "Oracle",
																	"nested_options": []
															},
															{
																	"id": 22,
																	"display_id": 22,
																	"value": "SmartRecruiter",
																	"label": "SmartRecruiter",
																	"nested_options": []
															}
													]
											},
											{
													"id": 23,
													"display_id": 23,
													"value": "Design",
													"label": "Design",
													"nested_options": [
															{
																	"id": 24,
																	"display_id": 24,
																	"value": "Photoshop",
																	"label": "Photoshop",
																	"nested_options": []
															},
															{
																	"id": 25,
																	"display_id": 25,
																	"value": "Creative Cloud",
																	"label": "Creative Cloud",
																	"nested_options": []
															},
															{
																	"id": 26,
																	"display_id": 26,
																	"value": "Canva",
																	"label": "Canva",
																	"nested_options": []
															}
													]
											}
									]
							},
							{
									"id": 27,
									"display_id": 27,
									"value": "Office Furniture",
									"label": "Office Furniture",
									"nested_options": [
											{
													"id": 28,
													"display_id": 28,
													"value": "Cabinet",
													"label": "Cabinet",
													"nested_options": []
											},
											{
													"id": 29,
													"display_id": 29,
													"value": "Desk",
													"label": "Desk",
													"nested_options": []
											},
											{
													"id": 30,
													"display_id": 30,
													"value": "Chair",
													"label": "Chair",
													"nested_options": []
											}
									]
							},
							{
									"id": 31,
									"display_id": 31,
									"value": "Office Equipment",
									"label": "Office Equipment",
									"nested_options": [
											{
													"id": 32,
													"display_id": 32,
													"value": "Laptop",
													"label": "Laptop",
													"nested_options": []
											},
											{
													"id": 33,
													"display_id": 33,
													"value": "Printer",
													"label": "Printer",
													"nested_options": []
											},
											{
													"id": 34,
													"display_id": 34,
													"value": "Desktop",
													"label": "Desktop",
													"nested_options": []
											}
									]
							},
							{
									"id": 35,
									"display_id": 35,
									"value": "Employee Benefits",
									"label": "Employee Benefits",
									"nested_options": [
											{
													"id": 36,
													"display_id": 36,
													"value": "Health Insurance",
													"label": "Health Insurance",
													"nested_options": []
											},
											{
													"id": 37,
													"display_id": 37,
													"value": "Life Insurance",
													"label": "Life Insurance",
													"nested_options": []
											},
											{
													"id": 38,
													"display_id": 38,
													"value": "Retirement",
													"label": "Retirement",
													"nested_options": []
											},
											{
													"id": 39,
													"display_id": 39,
													"value": "Tuition Reimbursement",
													"label": "Tuition Reimbursement",
													"nested_options": []
											},
											{
													"id": 40,
													"display_id": 40,
													"value": "Financial Assistance",
													"label": "Financial Assistance",
													"nested_options": []
											},
											{
													"id": 41,
													"display_id": 41,
													"value": "Relocation Assistance",
													"label": "Relocation Assistance",
													"nested_options": []
											}
									]
							},
							{
									"id": 42,
									"display_id": 42,
									"value": "Employee Records and Documents",
									"label": "Employee Records and Documents",
									"nested_options": [
											{
													"id": 43,
													"display_id": 43,
													"value": "Verification Letter",
													"label": "Verification Letter",
													"nested_options": []
											},
											{
													"id": 44,
													"display_id": 44,
													"value": "Visa",
													"label": "Visa",
													"nested_options": []
											}
									]
							},
							{
									"id": 45,
									"display_id": 45,
									"value": "Employee Onboarding/Offboarding",
									"label": "Employee Onboarding/Offboarding",
									"nested_options": [
											{
													"id": 46,
													"display_id": 46,
													"value": "Onboarding",
													"label": "Onboarding",
													"nested_options": []
											},
											{
													"id": 47,
													"display_id": 47,
													"value": "Offboarding",
													"label": "Offboarding",
													"nested_options": []
											},
											{
													"id": 48,
													"display_id": 48,
													"value": "Termination",
													"label": "Termination",
													"nested_options": []
											}
									]
							},
							{
									"id": 49,
									"display_id": 49,
									"value": "Talent Management",
									"label": "Talent Management",
									"nested_options": [
											{
													"id": 50,
													"display_id": 50,
													"value": "New role",
													"label": "New role",
													"nested_options": []
											},
											{
													"id": 51,
													"display_id": 51,
													"value": "Hiring request",
													"label": "Hiring request",
													"nested_options": []
											},
											{
													"id": 52,
													"display_id": 52,
													"value": "Internal Transfer",
													"label": "Internal Transfer",
													"nested_options": []
											}
									]
							},
							{
									"id": 53,
									"display_id": 53,
									"value": "Employee Relations",
									"label": "Employee Relations",
									"nested_options": [
											{
													"id": 54,
													"display_id": 54,
													"value": "Harrasment",
													"label": "Harrasment",
													"nested_options": []
											}
									]
							},
							{
									"id": 55,
									"display_id": 55,
									"value": "Workplace Access and Security",
									"label": "Workplace Access and Security",
									"nested_options": [
											{
													"id": 56,
													"display_id": 56,
													"value": "Access badge",
													"label": "Access badge",
													"nested_options": []
											},
											{
													"id": 57,
													"display_id": 57,
													"value": "Biometric system",
													"label": "Biometric system",
													"nested_options": []
											},
											{
													"id": 58,
													"display_id": 58,
													"value": "Surveillance system",
													"label": "Surveillance system",
													"nested_options": []
											},
											{
													"id": 59,
													"display_id": 59,
													"value": "Alarms",
													"label": "Alarms",
													"nested_options": []
											},
											{
													"id": 60,
													"display_id": 60,
													"value": "Lighting in parking lots",
													"label": "Lighting in parking lots",
													"nested_options": []
											},
											{
													"id": 61,
													"display_id": 61,
													"value": "After-hours access",
													"label": "After-hours access",
													"nested_options": []
											}
									]
							},
							{
									"id": 62,
									"display_id": 62,
									"value": "Travel",
									"label": "Travel",
									"nested_options": [
											{
													"id": 63,
													"display_id": 63,
													"value": "Accomodation",
													"label": "Accomodation",
													"nested_options": []
											},
											{
													"id": 64,
													"display_id": 64,
													"value": "Flight Booking",
													"label": "Flight Booking",
													"nested_options": []
											},
											{
													"id": 65,
													"display_id": 65,
													"value": "Car rental",
													"label": "Car rental",
													"nested_options": []
											}
									]
							},
							{
									"id": 66,
									"display_id": 66,
									"value": "Building and Grounds Maintenance",
									"label": "Building and Grounds Maintenance",
									"nested_options": [
											{
													"id": 67,
													"display_id": 67,
													"value": "Electrical",
													"label": "Electrical",
													"nested_options": []
											},
											{
													"id": 68,
													"display_id": 68,
													"value": "Plumbing",
													"label": "Plumbing",
													"nested_options": []
											},
											{
													"id": 69,
													"display_id": 69,
													"value": "HVAC",
													"label": "HVAC",
													"nested_options": []
											},
											{
													"id": 70,
													"display_id": 70,
													"value": "Furniture",
													"label": "Furniture",
													"nested_options": []
											},
											{
													"id": 71,
													"display_id": 71,
													"value": "Equipment",
													"label": "Equipment",
													"nested_options": []
											},
											{
													"id": 72,
													"display_id": 72,
													"value": "Painting",
													"label": "Painting",
													"nested_options": []
											},
											{
													"id": 73,
													"display_id": 73,
													"value": "Landscaping",
													"label": "Landscaping",
													"nested_options": []
											},
											{
													"id": 74,
													"display_id": 74,
													"value": "Pest Control",
													"label": "Pest Control",
													"nested_options": []
											},
											{
													"id": 75,
													"display_id": 75,
													"value": "Cleaning",
													"label": "Cleaning",
													"nested_options": []
											}
									]
							},
							{
									"id": 76,
									"display_id": 76,
									"value": "Vendor Document Review",
									"label": "Vendor Document Review",
									"nested_options": [
											{
													"id": 77,
													"display_id": 77,
													"value": "NDA",
													"label": "NDA",
													"nested_options": []
											},
											{
													"id": 78,
													"display_id": 78,
													"value": "POC",
													"label": "POC",
													"nested_options": []
											},
											{
													"id": 79,
													"display_id": 79,
													"value": "EULA",
													"label": "EULA",
													"nested_options": []
											},
											{
													"id": 80,
													"display_id": 80,
													"value": "SOW",
													"label": "SOW",
													"nested_options": []
											}
									]
							},
							{
									"id": 81,
									"display_id": 81,
									"value": "Payroll",
									"label": "Payroll",
									"nested_options": [
											{
													"id": 82,
													"display_id": 82,
													"value": "Setup",
													"label": "Setup",
													"nested_options": []
											},
											{
													"id": 83,
													"display_id": 83,
													"value": "Payslip",
													"label": "Payslip",
													"nested_options": []
											},
											{
													"id": 84,
													"display_id": 84,
													"value": "Salary",
													"label": "Salary",
													"nested_options": []
											},
											{
													"id": 85,
													"display_id": 85,
													"value": "Bonus",
													"label": "Bonus",
													"nested_options": []
											},
											{
													"id": 86,
													"display_id": 86,
													"value": "Overtime",
													"label": "Overtime",
													"nested_options": []
											}
									]
							},
							{
									"id": 87,
									"display_id": 87,
									"value": "Vendor Payment",
									"label": "Vendor Payment",
									"nested_options": [
											{
													"id": 88,
													"display_id": 88,
													"value": "New registration",
													"label": "New registration",
													"nested_options": []
											},
											{
													"id": 89,
													"display_id": 89,
													"value": "Modify details",
													"label": "Modify details",
													"nested_options": []
											},
											{
													"id": 90,
													"display_id": 90,
													"value": "Payment issues",
													"label": "Payment issues",
													"nested_options": []
											}
									]
							},
							{
									"id": 91,
									"display_id": 91,
									"value": "Customer Payment",
									"label": "Customer Payment",
									"nested_options": [
											{
													"id": 92,
													"display_id": 92,
													"value": "Refund",
													"label": "Refund",
													"nested_options": []
											},
											{
													"id": 93,
													"display_id": 93,
													"value": "Credit Note",
													"label": "Credit Note",
													"nested_options": []
											},
											{
													"id": 94,
													"display_id": 94,
													"value": "Invoice issues",
													"label": "Invoice issues",
													"nested_options": []
											}
									]
							},
							{
									"id": 95,
									"display_id": 95,
									"value": "Reimbursements and Advances",
									"label": "Reimbursements and Advances",
									"nested_options": [
											{
													"id": 96,
													"display_id": 96,
													"value": "Business Expenses",
													"label": "Business Expenses",
													"nested_options": []
											},
											{
													"id": 97,
													"display_id": 97,
													"value": "Corporate Credit Card",
													"label": "Corporate Credit Card",
													"nested_options": []
											},
											{
													"id": 98,
													"display_id": 98,
													"value": "Cash Advance",
													"label": "Cash Advance",
													"nested_options": []
											}
									]
							},
							{
									"id": 99,
									"display_id": 99,
									"value": "Legal Document Creation",
									"label": "Legal Document Creation",
									"nested_options": [
											{
													"id": 100,
													"display_id": 100,
													"value": "MOU",
													"label": "MOU",
													"nested_options": []
											},
											{
													"id": 101,
													"display_id": 101,
													"value": "NDA",
													"label": "NDA",
													"nested_options": []
											}
									]
							},
							{
									"id": 102,
									"display_id": 102,
									"value": "Legal Review - Vendor Documents",
									"label": "Legal Review - Vendor Documents",
									"nested_options": [
											{
													"id": 103,
													"display_id": 103,
													"value": "NDA",
													"label": "NDA",
													"nested_options": []
											},
											{
													"id": 104,
													"display_id": 104,
													"value": "POC",
													"label": "POC",
													"nested_options": []
											},
											{
													"id": 105,
													"display_id": 105,
													"value": "EULA",
													"label": "EULA",
													"nested_options": []
											},
											{
													"id": 106,
													"display_id": 106,
													"value": "SOW",
													"label": "SOW",
													"nested_options": []
											},
											{
													"id": 107,
													"display_id": 107,
													"value": "MSA",
													"label": "MSA",
													"nested_options": []
											}
									]
							},
							{
									"id": 108,
									"display_id": 108,
									"value": "Legal Review - Customer Documents",
									"label": "Legal Review - Customer Documents",
									"nested_options": [
											{
													"id": 109,
													"display_id": 109,
													"value": "NDA",
													"label": "NDA",
													"nested_options": []
											},
											{
													"id": 110,
													"display_id": 110,
													"value": "POC",
													"label": "POC",
													"nested_options": []
											},
											{
													"id": 111,
													"display_id": 111,
													"value": "EULA",
													"label": "EULA",
													"nested_options": []
											},
											{
													"id": 112,
													"display_id": 112,
													"value": "SOW",
													"label": "SOW",
													"nested_options": []
											},
											{
													"id": 113,
													"display_id": 113,
													"value": "MSA",
													"label": "MSA",
													"nested_options": []
											}
									]
							},
							{
									"id": 114,
									"display_id": 114,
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
									"created_at": "2024-08-02T15:48:27+05:30",
									"updated_at": "2024-08-02T15:48:27+05:30",
									"field_id": 12,
									"export_label": "Sub-Category"
							},
							{
									"name": "item_category",
									"id": 2,
									"label": "Item",
									"label_in_portal": "Item",
									"level": 3,
									"description": "Ticket Item",
									"created_at": "2024-08-02T15:48:27+05:30",
									"updated_at": "2024-08-02T15:48:27+05:30",
									"field_id": 12,
									"export_label": "Item"
							}
					],
					"sections": [],
					"export_label": "Category",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 22,
					"label": "Custom Dropdown 1",
					"description": "",
					"field_type": "custom_dropdown",
					"created_at": "2024-11-04T20:23:55+05:30",
					"updated_at": "2024-11-04T20:23:55+05:30",
					"position": 14,
					"required_for_closure": false,
					"workspace_id": 1,
					"name": "custom_dropdown_1",
					"default_field": false,
					"required_for_agents": false,
					"customers_can_edit": true,
					"label_for_customers": "Custom Dropdown 1",
					"required_for_customers": false,
					"displayed_to_customers": true,
					"belongs_to_section": false,
					"choices": [
							{
									"id": 11,
									"value": "First Choice",
									"display_id": 11,
									"label": "First Choice"
							},
							{
									"id": 12,
									"value": "Second Choice",
									"display_id": 12,
									"label": "Second Choice"
							},
							{
									"id": 13,
									"value": "Third Choice",
									"display_id": 13,
									"label": "Third Choice"
							}
					],
					"nested_fields": [],
					"sections": [],
					"export_label": "Custom Dropdown 1",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 23,
					"label": "Custom City",
					"description": "",
					"field_type": "custom_dropdown",
					"created_at": "2024-11-05T18:33:21+05:30",
					"updated_at": "2024-11-05T18:33:21+05:30",
					"position": 15,
					"required_for_closure": false,
					"workspace_id": 1,
					"name": "custom_city",
					"default_field": false,
					"required_for_agents": false,
					"customers_can_edit": true,
					"label_for_customers": "Custom City",
					"required_for_customers": false,
					"displayed_to_customers": true,
					"belongs_to_section": false,
					"choices": [
							{
									"id": 14,
									"value": "Delhi",
									"display_id": 14,
									"label": "Delhi"
							},
							{
									"id": 15,
									"value": "Mumbai",
									"display_id": 15,
									"label": "Mumbai"
							},
							{
									"id": 16,
									"value": "Kolkata",
									"display_id": 16,
									"label": "Kolkata"
							},
							{
									"id": 17,
									"value": "Chennai",
									"display_id": 17,
									"label": "Chennai"
							},
							{
									"id": 18,
									"value": "Bangalore",
									"display_id": 18,
									"label": "Bangalore"
							}
					],
					"nested_fields": [],
					"sections": [],
					"export_label": "Custom City",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			},
			{
					"id": 25,
					"label": "Custom Country",
					"description": "",
					"field_type": "custom_dropdown",
					"created_at": "2024-11-14T11:53:24+05:30",
					"updated_at": "2024-11-14T11:53:24+05:30",
					"position": 16,
					"required_for_closure": false,
					"workspace_id": 1,
					"name": "custom_country",
					"default_field": false,
					"required_for_agents": false,
					"customers_can_edit": true,
					"label_for_customers": "Custom Country",
					"required_for_customers": false,
					"displayed_to_customers": true,
					"belongs_to_section": false,
					"choices": [
							{
									"id": 21,
									"value": "India",
									"display_id": 21,
									"label": "India"
							},
							{
									"id": 22,
									"value": "USA",
									"display_id": 22,
									"label": "USA"
							}
					],
					"nested_fields": [],
					"sections": [],
					"export_label": "Custom Country",
					"content": null,
					"displayed_to_agents": true,
					"lookup_config": null,
					"deleted": false
			}
	],
	"meta": {
			"max_email_count": 50,
			"visible_type_field": null
	}
}

const changeFieldStatus = {
	"status": "Field Suggester configuration saved successfully"
}

export { fetchFieldsResponse, ticketFormFields, changeFieldStatus };
