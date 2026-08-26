export default {
  ticketFormFields: [
    {
      "name": "source",
      "label": "Source",
      "exportLabel": "Source",
      "description": "Ticket source",
      "fieldType": "default_source",
      "labelForCustomers": "Source",
      "position": 4,
      "defaultField": true,
      "requiredForClosure": false,
      "requiredForAgents": false,
      "customersCanEdit": false,
      "requiredForCustomers": false,
      "displayedToCustomers": false,
      "belongsToSection": false,
      "dateOnly": false,
      "portalCc": false,
      "portalCcTo": null,
      "choices": [{
        "id": 3,
        "visible": true,
        "value": "Phone"
      }, {
        "id": 1,
        "visible": true,
        "value": "Email"
      }, {
        "id": 2,
        "visible": true,
        "value": "Portal"
      }, {
        "id": 4,
        "visible": true,
        "value": "Chat"
      }, {
        "id": 5,
        "visible": true,
        "value": "Feedback Widget"
      }, {
        "id": 6,
        "visible": true,
        "value": "Yammer"
      }, {
        "id": 7,
        "visible": true,
        "value": "AWS CloudWatch"
      }, {
        "id": 8,
        "visible": true,
        "value": "PagerDuty"
      }, {
        "id": 9,
        "visible": true,
        "value": "Walk-up"
      }, {
        "id": 10,
        "visible": true,
        "value": "Slack"
      }, {
        "id": 12,
        "visible": true,
        "value": "Workplace"
      }, {
        "id": 13,
        "visible": true,
        "value": "Employee Onboarding"
      }, {
        "id": 15,
        "visible": true,
        "value": "MS Teams"
      }, {
        "id": 16,
        "visible": true,
        "value": "Freshdesk"
      }],
      "fieldOptions": null,
      "nestedFields": [],
      "sections": []
    },
    {
      "name": "status",
      "label": "Status",
      "exportLabel": "Status",
      "description": "Ticket status",
      "fieldType": "default_status",
      "labelForCustomers": "Status",
      "position": 5,
      "defaultField": true,
      "requiredForClosure": false,
      "requiredForAgents": true,
      "customersCanEdit": false,
      "requiredForCustomers": false,
      "displayedToCustomers": true,
      "belongsToSection": false,
      "dateOnly": false,
      "portalCc": false,
      "portalCcTo": null,
      "choices": [{
        "id": 2,
        "value": "Open",
        "requester_display_value": "Being Processed",
        "stop_sla_timer": false
      }, {
        "id": 3,
        "value": "Pending",
        "requester_display_value": "Awaiting your Reply",
        "stop_sla_timer": true
      }, {
        "id": 4,
        "value": "Resolved",
        "requester_display_value": "This ticket has been Resolved",
        "stop_sla_timer": true
      }, {
        "id": 5,
        "value": "Closed",
        "requester_display_value": "This ticket has been Closed",
        "stop_sla_timer": true
      }],
      "fieldOptions": null,
      "nestedFields": [],
      "sections": []
    },
    {
      "name": "department",
      "label": "Department",
      "exportLabel": "Department",
      "description": "Select the department, the ticket belongs to.",
      "fieldType": "default_department",
      "labelForCustomers": "Department",
      "position": 11,
      "defaultField": true,
      "requiredForClosure": false,
      "requiredForAgents": false,
      "customersCanEdit": false,
      "requiredForCustomers": false,
      "displayedToCustomers": false,
      "belongsToSection": false,
      "dateOnly": false,
      "portalCc": false,
      "portalCcTo": null,
      "choices": [{
        "id": 3,
        "value": "Customer Support"
      }, {
        "id": 1,
        "value": "Development"
      }, {
        "id": 4,
        "value": "Finance"
      }, {
        "id": 5,
        "value": "HR"
      }, {
        "id": 7,
        "value": "IT"
      }, {
        "id": 6,
        "value": "Operations"
      }, {
        "id": 2,
        "value": "Sales"
      }],
      "fieldOptions": null,
      "nestedFields": [],
      "sections": []
    },
    {
      "name": "workspace_id",
      "label": "Workspace",
      "exportLabel": "Workspace",
      "description": "Select the workspace, the ticket belongs to.",
      "fieldType": "default_workspace",
      "labelForCustomers": "Workspace",
      "position": 11,
      "defaultField": true,
      "requiredForClosure": false,
      "requiredForAgents": false,
      "customersCanEdit": false,
      "requiredForCustomers": false,
      "displayedToCustomers": false,
      "belongsToSection": false,
      "dateOnly": false,
      "portalCc": false,
      "portalCcTo": null,
      "choices": [{
        "id": 3,
        "value": "Customer Support"
      }, {
        "id": 1,
        "value": "Development"
      }, {
        "id": 4,
        "value": "Finance"
      }, {
        "id": 5,
        "value": "HR"
      }, {
        "id": 7,
        "value": "IT"
      }, {
        "id": 6,
        "value": "Operations"
      }, {
        "id": 2,
        "value": "Sales"
      }],
      "fieldOptions": null,
      "nestedFields": [],
      "sections": []
    },
    {
      "name": "category",
      "label": "Category",
      "exportLabel": "Category",
      "description": "Ticket category",
      "fieldType": "default_category",
      "labelForCustomers": "Category",
      "position": 13,
      "defaultField": true,
      "requiredForClosure": false,
      "requiredForAgents": false,
      "customersCanEdit": false,
      "requiredForCustomers": false,
      "displayedToCustomers": false,
      "belongsToSection": false,
      "dateOnly": false,
      "portalCc": false,
      "portalCcTo": null,
      "choices": [{
        "id": 1,
        "display_id": 267,
        "value": "Hardware",
        "label": "Hardware",
        "nested_options": [{
          "id": 2,
          "display_id": 268,
          "value": "Computer",
          "label": "Computer",
          "nested_options": [{
            "id": 3,
            "display_id": 269,
            "value": "Mac",
            "label": "Mac",
            "nested_options": []
          },
          {
            "id": 4,
            "display_id": 270,
            "value": "PC",
            "label": "PC",
            "nested_options": []
          }
          ]
        },
        {
          "id": 5,
          "display_id": 271,
          "value": "Printer",
          "label": "Printer",
          "nested_options": []
        },
        {
          "id": 6,
          "display_id": 272,
          "value": "Phone",
          "label": "Phone",
          "nested_options": []
        },
        {
          "id": 7,
          "display_id": 273,
          "value": "Peripherals",
          "label": "Peripherals",
          "nested_options": [{
            "id": 8,
            "display_id": 274,
            "value": "Router",
            "label": "Router",
            "nested_options": []
          },
          {
            "id": 9,
            "display_id": 275,
            "value": "Switch",
            "label": "Switch",
            "nested_options": []
          },
          {
            "id": 10,
            "display_id": 276,
            "value": "Access point",
            "label": "Access point",
            "nested_options": []
          }
          ]
        }
        ]
      }, {
        "id": 11,
        "display_id": 277,
        "value": "Software",
        "label": "Software",
        "nested_options": [{
          "id": 12,
          "display_id": 278,
          "value": "MS Office",
          "label": "MS Office",
          "nested_options": []
        },
        {
          "id": 13,
          "display_id": 279,
          "value": "Adobe Reader",
          "label": "Adobe Reader",
          "nested_options": []
        },
        {
          "id": 14,
          "display_id": 280,
          "value": "Windows",
          "label": "Windows",
          "nested_options": []
        },
        {
          "id": 15,
          "display_id": 281,
          "value": "Chrome",
          "label": "Chrome",
          "nested_options": []
        }
        ]
      }, {
        "id": 16,
        "display_id": 282,
        "value": "Network",
        "label": "Network",
        "nested_options": [{
          "id": 17,
          "display_id": 283,
          "value": "Access",
          "label": "Access",
          "nested_options": []
        },
        {
          "id": 18,
          "display_id": 284,
          "value": "Connectivity",
          "label": "Connectivity",
          "nested_options": []
        }
        ]
      }, {
        "id": 19,
        "display_id": 285,
        "value": "Other",
        "label": "Other",
        "nested_options": []
      }],
      "fieldOptions": null,
      "nestedFields": [{
        "name": "sub_category",
        "id": 1,
        "label": "Sub-Category",
        "label_in_portal": "Sub-Category",
        "level": 2,
        "description": "Ticket Sub Category",
        "created_at": "2021-11-29T21:30:03+05:30",
        "updated_at": "2021-11-29T21:30:03+05:30",
        "field_id": 13,
        "export_label": "Sub-Category"
      }, {
        "name": "item_category",
        "id": 2,
        "label": "Item",
        "label_in_portal": "Item",
        "level": 3,
        "description": "Ticket Item",
        "created_at": "2021-11-29T21:30:03+05:30",
        "updated_at": "2021-11-29T21:30:03+05:30",
        "field_id": 13,
        "export_label": "Item"
      }],
      "sections": []
    }
  ],
  ticketFormSchema: [
    {
      "name": "source",
      "label": "Source",
      "inputType": "power-select-field",
      "editable": true,
      "optionLabelPath": "value",
      "optionValuePath": "id",
      "placeholder": "Select",
      "fieldOptions": {
        "allowClear": false
      },
      "renderInPlace": true,
      "disableCamelize": false,
      "required": false,
      "getChoices": [{
        "id": "3",
        "value": "Phone"
      }, {
        "id": "1",
        "value": "Email"
      }, {
        "id": "2",
        "value": "Portal"
      }, {
        "id": "4",
        "value": "Chat"
      }, {
        "id": "5",
        "value": "Feedback Widget"
      }, {
        "id": "6",
        "value": "Yammer"
      }, {
        "id": "7",
        "value": "AWS CloudWatch"
      }, {
        "id": "8",
        "value": "PagerDuty"
      }, {
        "id": "9",
        "value": "Walk-up"
      }, {
        "id": "10",
        "value": "Slack"
      }, {
        "id": "12",
        "value": "Workplace"
      }, {
        "id": "13",
        "value": "Employee Onboarding"
      }, {
        "id": "15",
        "value": "MS Teams"
      }, {
        "id": "16",
        "value": "Freshdesk"
      }],
      "fieldClasses": "",
      "requiredForClosure": false
    },
    {
      "name": "department_id",
      "label": "Department",
      "inputType": "power-select-field",
      "editable": true,
      "optionLabelPath": "value",
      "optionValuePath": "id",
      "placeholder": "Select",
      "fieldOptions": {
        "allowClear": true
      },
      "renderInPlace": true,
      "disableCamelize": false,
      "required": false,
      "getChoices": [{
        "id": "3",
        "value": "Customer Support"
      }, {
        "id": "1",
        "value": "Development"
      }, {
        "id": "4",
        "value": "Finance"
      }, {
        "id": "5",
        "value": "HR"
      }, {
        "id": "7",
        "value": "IT"
      }, {
        "id": "6",
        "value": "Operations"
      }, {
        "id": "2",
        "value": "Sales"
      }],
      "fieldClasses": "",
      "allowNull": true,
      "requiredForClosure": false
    },

    {
      "name": "workspace_id",
      "label": "Workspace",
      "inputType": "power-select-field",
      "editable": true,
      "optionLabelPath": "value",
      "optionValuePath": "id",
      "placeholder": "Select",
      "fieldOptions": {
        "allowClear": true
      },
      "renderInPlace": true,
      "disableCamelize": false,
      "required": false,
      "getChoices": [{
        "id": "3",
        "value": "Customer Support"
      }, {
        "id": "1",
        "value": "Development"
      }, {
        "id": "4",
        "value": "Finance"
      }, {
        "id": "5",
        "value": "HR"
      }, {
        "id": "7",
        "value": "IT"
      }, {
        "id": "6",
        "value": "Operations"
      }, {
        "id": "2",
        "value": "Sales"
      }],
      "fieldClasses": "",
      "allowNull": true,
      "requiredForClosure": false
    },
    {
      "name": "category",
      "label": "Category",
      "getChoices": [{
        "id": "1",
        "value": "Hardware",
        "label": "Hardware",
        "dependentIds": {
          "choice": ["2", "5", "6", "7"]
        }
      }, {
        "id": "11",
        "value": "Software",
        "label": "Software",
        "dependentIds": {
          "choice": ["12", "13", "14", "15"]
        }
      }, {
        "id": "16",
        "value": "Network",
        "label": "Network",
        "dependentIds": {
          "choice": ["17", "18"]
        }
      }, {
        "id": "19",
        "value": "Other",
        "label": "Other",
        "dependentIds": {
          "choice": []
        }
      }],
      "inputType": "power-select-dependent-field",
      "optionLabelPath": "label",
      "optionValuePath": "value",
      "placeholder": "Select",
      "fieldOptions": {
        "allowClear": true
      },
      "editable": true,
      "renderInPlace": true,
      "disableCamelize": false,
      "required": false,
      "fieldClasses": "nested-parent-field",
      "fields": [{
        "name": "sub_category",
        "inputType": "power-select-dependent-field",
        "getChoices": [{
          "id": "2",
          "value": "Computer",
          "label": "Computer",
          "dependentIds": {
            "choice": ["3", "4"]
          }
        },
        {
          "id": "5",
          "value": "Printer",
          "label": "Printer",
          "dependentIds": {
            "choice": []
          }
        },
        {
          "id": "6",
          "value": "Phone",
          "label": "Phone",
          "dependentIds": {
            "choice": []
          }
        },
        {
          "id": "7",
          "value": "Peripherals",
          "label": "Peripherals",
          "dependentIds": {
            "choice": ["8", "9", "10"]
          }
        },
        {
          "id": "12",
          "value": "MS Office",
          "label": "MS Office",
          "dependentIds": {
            "choice": []
          }
        },
        {
          "id": "13",
          "value": "Adobe Reader",
          "label": "Adobe Reader",
          "dependentIds": {
            "choice": []
          }
        },
        {
          "id": "14",
          "value": "Windows",
          "label": "Windows",
          "dependentIds": {
            "choice": []
          }
        },
        {
          "id": "15",
          "value": "Chrome",
          "label": "Chrome",
          "dependentIds": {
            "choice": []
          }
        },
        {
          "id": "17",
          "value": "Access",
          "label": "Access",
          "dependentIds": {
            "choice": []
          }
        },
        {
          "id": "18",
          "value": "Connectivity",
          "label": "Connectivity",
          "dependentIds": {
            "choice": []
          }
        }
        ],
        "optionLabelPath": "label",
        "optionValuePath": "value",
        "placeholder": "Select",
        "fieldOptions": {
          "allowClear": true
        },
        "editable": true,
        "renderInPlace": true,
        "disableCamelize": false,
        "required": false,
        "fieldClasses": "nested-first-level",
        "label": "Sub-Category",
        "fields": [{
          "name": "item_category",
          "inputType": "power-select-dependent-field",
          "getChoices": [{
            "id": "3",
            "value": "Mac",
            "label": "Mac"
          },
          {
            "id": "4",
            "value": "PC",
            "label": "PC"
          },
          {
            "id": "8",
            "value": "Router",
            "label": "Router"
          },
          {
            "id": "9",
            "value": "Switch",
            "label": "Switch"
          },
          {
            "id": "10",
            "value": "Access point",
            "label": "Access point"
          }
          ],
          "optionLabelPath": "label",
          "optionValuePath": "value",
          "placeholder": "Select",
          "fieldOptions": {
            "allowClear": true
          },
          "editable": true,
          "renderInPlace": true,
          "disableCamelize": false,
          "required": false,
          "fieldClasses": "nested-second-level",
          "label": "Item",
          "fields": [],
          "allowNull": true
        }],
        "allowNull": true
      }],
      "allowNull": true,
      "requiredForClosure": false
    },
    {
      "name": "status",
      "label": "Status",
      "inputType": "power-select-field",
      "editable": true,
      "optionLabelPath": "value",
      "optionValuePath": "id",
      "placeholder": "Select",
      "fieldOptions": {
        "allowClear": false
      },
      "renderInPlace": true,
      "disableCamelize": false,
      "required": true,
      "getChoices": [{
        "id": "2",
        "value": "Open",
        "requester_display_value": "Being Processed",
        "stop_sla_timer": false
      }, {
        "id": "3",
        "value": "Pending",
        "requester_display_value": "Awaiting your Reply",
        "stop_sla_timer": true
      }, {
        "id": "4",
        "value": "Resolved",
        "requester_display_value": "This ticket has been Resolved",
        "stop_sla_timer": true
      }, {
        "id": "5",
        "value": "Closed",
        "requester_display_value": "This ticket has been Closed",
        "stop_sla_timer": true
      }],
      "fieldClasses": "",
      "requiredForClosure": false
    },
    {
      "name": "priority",
      "label": "Priority",
      "allowNull": false,
      "position": null,
      "inputType": "power-select-field",
      "editable": true,
      "optionLabelPath": "value",
      "optionValuePath": "id",
      "placeholder": "Select",
      "fieldOptions": {
        "allowClear": false,
        "optionsComponent": "form-fields/priority-field/select-option",
        "selectedItemComponent": "form-fields/priority-field/selected-option"
      },
      "renderInPlace": true,
      "searchEnabled": false,
      "disableCamelize": false,
      "required": true,
      "getChoices": [{"id": "1", "value": "Low"}, {"id": "2", "value": "Medium"}, {"id": "3", "value": "High"}, {"id": "4", "value": "Urgent"}],
      "fieldClasses": "priority-field",
      "requiredForClosure": false,
      "hidden": false
    }
  ],
  
  postPopulateSRNested1: {
    "parent_id": null,
    "custom": true,
    "editable": true,
    "position": 11,
    "deleted": false,
    "required": false,
    "visible": true,
    "column_type_blob": false,
    "nodegroup_skip": false,
    "validatable": true,
    "builder": true,
    "internal": true,
    "field_class": "",
    "link": "",
    "placeholder": "",
    "id": "65ef4ea6-aa1d-4fc5-bbb5-fb969bd53946",
    "account_id": 1,
    "form_id": 14,
    "name": "stage_1",
    "column_name": "string_ri_05",
    "label": "Stage 1",
    "type": 1003,
    "field_options": {
        "visible_in_agent_portal": "true",
        "pdf": "true",
        "required_for_create": "false",
        "visible_in_portal": "true",
        "visible_in_public": "false",
        "required_for_closure": "false",
        "dependent": "true"
    },
    "derived": false,
    "reference": {
        "form_id": null,
        "field_id": null
    },
    "choices": [
        {
            "id": "Hardware_0",
            "account_id": 1,
            "type": null,
            "internal_name": null,
            "value": "Hardware",
            "position": 1,
            "editable": false,
            "custom": false,
            "dependent_ids": {
                "choice": [
                    "Hand Tools_1"
                ]
            },
            "field_id": "65ef4ea6-aa1d-4fc5-bbb5-fb969bd53946"
        }
    ],
    "fields": [
        {
            "parent_id": "65ef4ea6-aa1d-4fc5-bbb5-fb969bd53946",
            "custom": true,
            "editable": true,
            "position": 1,
            "deleted": false,
            "required": false,
            "visible": true,
            "column_type_blob": false,
            "nodegroup_skip": false,
            "validatable": true,
            "builder": true,
            "internal": true,
            "field_class": "",
            "link": "",
            "placeholder": "",
            "id": "711804d4-dfc0-4576-bfcd-f7020f0b5f15",
            "account_id": 1,
            "form_id": 14,
            "name": "stage_2",
            "column_name": "string_ri_04",
            "label": "Stage 2",
            "type": 1003,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "visible_in_portal": "true",
                "visible_in_public": "false",
                "dependent": "true"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [
                {
                    "id": "Hand Tools_1",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "Hand Tools",
                    "position": 1,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {
                        "choice": [
                            "Screw Driver_2"
                        ]
                    },
                    "field_id": "711804d4-dfc0-4576-bfcd-f7020f0b5f15"
                }
            ],
            "fields": [
                {
                    "parent_id": "711804d4-dfc0-4576-bfcd-f7020f0b5f15",
                    "custom": true,
                    "editable": true,
                    "position": 1,
                    "deleted": false,
                    "required": false,
                    "visible": true,
                    "column_type_blob": false,
                    "nodegroup_skip": false,
                    "validatable": true,
                    "builder": true,
                    "internal": true,
                    "field_class": "",
                    "link": "",
                    "placeholder": "",
                    "id": "22f2151a-c87e-4959-ae26-fe3ea59954ea",
                    "account_id": 1,
                    "form_id": 14,
                    "name": "stage_3",
                    "column_name": "string_ri_03",
                    "label": "Stage 3",
                    "type": 1003,
                    "field_options": {
                        "visible_in_agent_portal": "true",
                        "pdf": "true",
                        "visible_in_portal": "true",
                        "visible_in_public": "false",
                        "dependent": "true"
                    },
                    "derived": false,
                    "reference": {
                        "form_id": null,
                        "field_id": null
                    },
                    "choices": [
                        {
                            "id": "Screw Driver_2",
                            "account_id": 1,
                            "type": null,
                            "internal_name": null,
                            "value": "Screw Driver",
                            "position": 1,
                            "editable": false,
                            "custom": false,
                            "dependent_ids": {
                                "choice": []
                            },
                            "field_id": "22f2151a-c87e-4959-ae26-fe3ea59954ea"
                        }
                    ],
                    "fields": [],
                    "regex": {}
                }
            ],
            "regex": {}
        }
    ],
    "regex": {}
  },
  postRemoveSRNested1: {
    "parent_id": null,
    "custom": true,
    "editable": true,
    "position": 11,
    "deleted": false,
    "required": false,
    "visible": true,
    "column_type_blob": false,
    "nodegroup_skip": false,
    "validatable": true,
    "builder": true,
    "internal": true,
    "field_class": "",
    "link": "",
    "placeholder": "",
    "id": "65ef4ea6-aa1d-4fc5-bbb5-fb969bd53946",
    "account_id": 1,
    "form_id": 14,
    "name": "stage_1",
    "column_name": "string_ri_05",
    "label": "Stage 1",
    "type": 1003,
    "field_options": {
        "visible_in_agent_portal": "true",
        "pdf": "true",
        "required_for_create": "false",
        "visible_in_portal": "true",
        "visible_in_public": "false",
        "required_for_closure": "false",
        "dependent": "true"
    },
    "derived": false,
    "reference": {
        "form_id": null,
        "field_id": null
    },
    "choices": [
        {
            "id": "Software_7",
            "account_id": 1,
            "type": null,
            "internal_name": null,
            "value": "Software",
            "position": 2,
            "editable": false,
            "custom": false,
            "dependent_ids": {
                "choice": [
                    "Installable_8",
                    "Browsers_11"
                ]
            },
            "field_id": "65ef4ea6-aa1d-4fc5-bbb5-fb969bd53946"
        },
        {
            "id": "Others_14",
            "account_id": 1,
            "type": null,
            "internal_name": null,
            "value": "Others",
            "position": 3,
            "editable": false,
            "custom": false,
            "dependent_ids": {
                "choice": []
            },
            "field_id": "65ef4ea6-aa1d-4fc5-bbb5-fb969bd53946"
        }
    ],
    "fields": [
        {
            "parent_id": "65ef4ea6-aa1d-4fc5-bbb5-fb969bd53946",
            "custom": true,
            "editable": true,
            "position": 1,
            "deleted": false,
            "required": false,
            "visible": true,
            "column_type_blob": false,
            "nodegroup_skip": false,
            "validatable": true,
            "builder": true,
            "internal": true,
            "field_class": "",
            "link": "",
            "placeholder": "",
            "id": "711804d4-dfc0-4576-bfcd-f7020f0b5f15",
            "account_id": 1,
            "form_id": 14,
            "name": "stage_2",
            "column_name": "string_ri_04",
            "label": "Stage 2",
            "type": 1003,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "visible_in_portal": "true",
                "visible_in_public": "false",
                "dependent": "true"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [
                {
                    "id": "Machines_4",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "Machines",
                    "position": 2,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {
                        "choice": [
                            "Drilling_5",
                            "Cutters_6"
                        ]
                    },
                    "field_id": "711804d4-dfc0-4576-bfcd-f7020f0b5f15"
                },
                {
                    "id": "Installable_8",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "Installable",
                    "position": 3,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {
                        "choice": [
                            "MS Office_9",
                            "Antivirus_10"
                        ]
                    },
                    "field_id": "711804d4-dfc0-4576-bfcd-f7020f0b5f15"
                },
                {
                    "id": "Browsers_11",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "Browsers",
                    "position": 4,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {
                        "choice": [
                            "Chrome_12",
                            "Firefox_13"
                        ]
                    },
                    "field_id": "711804d4-dfc0-4576-bfcd-f7020f0b5f15"
                }
            ],
            "fields": [
                {
                    "parent_id": "711804d4-dfc0-4576-bfcd-f7020f0b5f15",
                    "custom": true,
                    "editable": true,
                    "position": 1,
                    "deleted": false,
                    "required": false,
                    "visible": true,
                    "column_type_blob": false,
                    "nodegroup_skip": false,
                    "validatable": true,
                    "builder": true,
                    "internal": true,
                    "field_class": "",
                    "link": "",
                    "placeholder": "",
                    "id": "22f2151a-c87e-4959-ae26-fe3ea59954ea",
                    "account_id": 1,
                    "form_id": 14,
                    "name": "stage_3",
                    "column_name": "string_ri_03",
                    "label": "Stage 3",
                    "type": 1003,
                    "field_options": {
                        "visible_in_agent_portal": "true",
                        "pdf": "true",
                        "visible_in_portal": "true",
                        "visible_in_public": "false",
                        "dependent": "true"
                    },
                    "derived": false,
                    "reference": {
                        "form_id": null,
                        "field_id": null
                    },
                    "choices": [
                        {
                            "id": "Hammer_3",
                            "account_id": 1,
                            "type": null,
                            "internal_name": null,
                            "value": "Hammer",
                            "position": 2,
                            "editable": false,
                            "custom": false,
                            "dependent_ids": {
                                "choice": []
                            },
                            "field_id": "22f2151a-c87e-4959-ae26-fe3ea59954ea"
                        },
                        {
                            "id": "Drilling_5",
                            "account_id": 1,
                            "type": null,
                            "internal_name": null,
                            "value": "Drilling",
                            "position": 3,
                            "editable": false,
                            "custom": false,
                            "dependent_ids": {
                                "choice": []
                            },
                            "field_id": "22f2151a-c87e-4959-ae26-fe3ea59954ea"
                        },
                        {
                            "id": "Cutters_6",
                            "account_id": 1,
                            "type": null,
                            "internal_name": null,
                            "value": "Cutters",
                            "position": 4,
                            "editable": false,
                            "custom": false,
                            "dependent_ids": {
                                "choice": []
                            },
                            "field_id": "22f2151a-c87e-4959-ae26-fe3ea59954ea"
                        },
                        {
                            "id": "MS Office_9",
                            "account_id": 1,
                            "type": null,
                            "internal_name": null,
                            "value": "MS Office",
                            "position": 5,
                            "editable": false,
                            "custom": false,
                            "dependent_ids": {
                                "choice": []
                            },
                            "field_id": "22f2151a-c87e-4959-ae26-fe3ea59954ea"
                        },
                        {
                            "id": "Antivirus_10",
                            "account_id": 1,
                            "type": null,
                            "internal_name": null,
                            "value": "Antivirus",
                            "position": 6,
                            "editable": false,
                            "custom": false,
                            "dependent_ids": {
                                "choice": []
                            },
                            "field_id": "22f2151a-c87e-4959-ae26-fe3ea59954ea"
                        },
                        {
                            "id": "Chrome_12",
                            "account_id": 1,
                            "type": null,
                            "internal_name": null,
                            "value": "Chrome",
                            "position": 7,
                            "editable": false,
                            "custom": false,
                            "dependent_ids": {
                                "choice": []
                            },
                            "field_id": "22f2151a-c87e-4959-ae26-fe3ea59954ea"
                        },
                        {
                            "id": "Firefox_13",
                            "account_id": 1,
                            "type": null,
                            "internal_name": null,
                            "value": "Firefox",
                            "position": 8,
                            "editable": false,
                            "custom": false,
                            "dependent_ids": {
                                "choice": []
                            },
                            "field_id": "22f2151a-c87e-4959-ae26-fe3ea59954ea"
                        }
                    ],
                    "fields": [],
                    "regex": {}
                }
            ],
            "regex": {}
        }
    ],
    "regex": {}
  }
}
