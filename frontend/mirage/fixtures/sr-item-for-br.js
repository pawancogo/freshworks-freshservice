export default {
    "id": 14,
    "created_at": "2022-03-04T12:46:14+05:30",
    "updated_at": "2022-03-21T18:45:38+05:30",
    "name": "Dell Monitor",
    "delivery_time": 24,
    "display_id": 14,
    "category_id": 1,
    "product_id": null,
    "quantity": null,
    "deleted": false,
    "icon_name": "service-catalog-dell-monitor-new",
    "group_visibility": 1,
    "agent_group_visibility": 1,
    "item_type": 1,
    "ci_type_id": 12,
    "visibility": 2,
    "cost_visibility": true,
    "delivery_time_visibility": true,
    "botified": false,
    "allow_attachments": true,
    "allow_quantity": true,
    "is_bundle": false,
    "create_child": false,
    "configs": {
        "attachment_mandatory": false,
        "subject": "Request for {{requested_for}} : {{item.name}}"
    },
    "description": "Dell 22 inch Monitor\n",
    "short_description": "Request for a new Monitor",
    "cost": "87.50",
    "custom_fields": [
        {
            "parent_id": null,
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
            "id": "389a9449-a3d1-4047-aa96-f9224ddd9cf7",
            "account_id": 1,
            "form_id": 14,
            "name": "model_name",
            "column_name": "string_ri_01",
            "label": "Model name",
            "type": 1001,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "required_for_create": "false",
                "visible_in_portal": "true",
                "visible_in_public": "false",
                "required_for_closure": "false"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [],
            "fields": [],
            "regex": {}
        },
        {
            "parent_id": null,
            "custom": true,
            "editable": true,
            "position": 2,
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
            "id": "37da6405-a6a3-4762-9672-a5589bd741c6",
            "account_id": 1,
            "form_id": 14,
            "name": "dimensions",
            "column_name": "string_ri_02",
            "label": "Dimensions",
            "type": 1003,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "required_for_create": "false",
                "visible_in_portal": "true",
                "visible_in_public": "false",
                "required_for_closure": "false"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [
                {
                    "id": "59e04bfd-3d26-4f2f-8a96-2deab193b01e",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "height",
                    "position": 1,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {},
                    "field_id": "37da6405-a6a3-4762-9672-a5589bd741c6"
                },
                {
                    "id": "831b8b7e-7062-4527-9fb1-b36bbc15a96d",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "width",
                    "position": 2,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {},
                    "field_id": "37da6405-a6a3-4762-9672-a5589bd741c6"
                },
                {
                    "id": "a7eee902-e97f-4eb3-8659-280b508bdace",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "First Choice",
                    "position": 3,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {},
                    "field_id": "37da6405-a6a3-4762-9672-a5589bd741c6"
                }
            ],
            "fields": [],
            "regex": {}
        },
        {
            "parent_id": null,
            "custom": true,
            "editable": true,
            "position": 3,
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
            "id": "dcebf333-dd4a-4716-814f-a9d1105a460e",
            "account_id": 1,
            "form_id": 14,
            "name": "agents_lookup",
            "column_name": "lf_bigint_01",
            "label": "Agents Lookup",
            "type": 501,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "required_for_create": "false",
                "visible_in_portal": "true",
                "link": "/lookup_choices",
                "visible_in_public": "false",
                "required_for_closure": "false",
                "conditions": "{\"agent\":[],\"requester\":[]}",
                "same_as_agent": "true",
                "data_source": "3"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [],
            "fields": [],
            "regex": {}
        },
        {
            "parent_id": null,
            "custom": true,
            "editable": true,
            "position": 4,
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
            "id": "09d58c96-e1d7-4e90-805b-f25efa1c58b8",
            "account_id": 1,
            "form_id": 14,
            "name": "multi_agents_lookup",
            "column_name": "msf_ri_02",
            "label": "Multi agents lookup",
            "type": 502,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "required_for_create": "false",
                "visible_in_portal": "true",
                "link": "/lookup_choices",
                "visible_in_public": "false",
                "required_for_closure": "false",
                "conditions": "{\"agent\":[],\"requester\":[]}",
                "same_as_agent": "true",
                "data_source": "3"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [],
            "fields": [],
            "regex": {}
        },
        {
            "parent_id": null,
            "custom": true,
            "editable": true,
            "position": 5,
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
            "id": "2db1c2d3-315e-4b93-bfdc-a2eaa27eb247",
            "account_id": 1,
            "form_id": 14,
            "name": "single_users",
            "column_name": "lf_bigint_04",
            "label": "Single Users",
            "type": 501,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "required_for_create": "false",
                "visible_in_portal": "true",
                "link": "/lookup_choices",
                "visible_in_public": "false",
                "required_for_closure": "false",
                "conditions": "{\"agent\":[],\"requester\":[]}",
                "same_as_agent": "true",
                "data_source": "5"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [],
            "fields": [],
            "regex": {}
        },
        {
            "parent_id": null,
            "custom": true,
            "editable": true,
            "position": 6,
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
            "id": "59a68d81-9803-4692-92f3-a658a7d11791",
            "account_id": 1,
            "form_id": 14,
            "name": "multi_users",
            "column_name": "msf_ri_03",
            "label": "Multi Users",
            "type": 502,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "required_for_create": "false",
                "visible_in_portal": "true",
                "link": "/lookup_choices",
                "visible_in_public": "false",
                "required_for_closure": "false",
                "conditions": "{\"agent\":[],\"requester\":[]}",
                "same_as_agent": "true",
                "data_source": "5"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [],
            "fields": [],
            "regex": {}
        },
        {
            "parent_id": null,
            "custom": true,
            "editable": true,
            "position": 7,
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
            "id": "9ffce22f-dc8f-4fb8-86d4-61daa37571bd",
            "account_id": 1,
            "form_id": 14,
            "name": "co_lookup_2",
            "column_name": "lf_bigint_03",
            "label": "CO lookup 2",
            "type": 501,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "bo_id": "1",
                "required_for_create": "false",
                "visible_in_portal": "true",
                "link": "/lookup_choices",
                "visible_in_public": "false",
                "required_for_closure": "false",
                "conditions": "{\"agent\":[],\"requester\":[]}",
                "same_as_agent": "true",
                "data_source": "bo_1"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [],
            "fields": [],
            "regex": {}
        },
        {
            "parent_id": null,
            "custom": true,
            "editable": true,
            "position": 8,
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
            "id": "a81cc7b9-c07e-4107-af4c-bd0777f34f7e",
            "account_id": 1,
            "form_id": 14,
            "name": "url",
            "column_name": "string_ri_06",
            "label": "URL",
            "type": 1009,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "required_for_create": "false",
                "visible_in_portal": "true",
                "visible_in_public": "false",
                "required_for_closure": "false"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [],
            "fields": [],
            "regex": {}
        },
        {
            "parent_id": null,
            "custom": true,
            "editable": true,
            "position": 10,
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
            "id": "4b603713-058f-43f7-9c8c-f31cec9fc201",
            "account_id": 1,
            "form_id": 14,
            "name": "color",
            "column_name": "msf_ri_01",
            "label": "Color",
            "type": 1019,
            "field_options": {
                "visible_in_agent_portal": "true",
                "pdf": "true",
                "required_for_create": "false",
                "visible_in_portal": "true",
                "visible_in_public": "false",
                "required_for_closure": "false"
            },
            "derived": false,
            "reference": {
                "form_id": null,
                "field_id": null
            },
            "choices": [
                {
                    "id": "a89835aa-f9f2-41f6-b0f6-323bcf9be76d",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "Silver",
                    "position": 1,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {},
                    "field_id": "4b603713-058f-43f7-9c8c-f31cec9fc201"
                },
                {
                    "id": "f1d7e27f-f6f2-4265-a87b-9cc50b81145c",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "Grey",
                    "position": 2,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {},
                    "field_id": "4b603713-058f-43f7-9c8c-f31cec9fc201"
                },
                {
                    "id": "4cebb6be-3285-4426-858b-b607594cde89",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "Black",
                    "position": 3,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {},
                    "field_id": "4b603713-058f-43f7-9c8c-f31cec9fc201"
                },
                {
                    "id": "1970d4e1-0569-4564-8846-72e5ad7a4ab6",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "Inspiron",
                    "position": 4,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {},
                    "field_id": "4b603713-058f-43f7-9c8c-f31cec9fc201"
                },
                {
                    "id": "5e75037a-aa9b-449a-a2d8-67b9ca710850",
                    "account_id": 1,
                    "type": null,
                    "internal_name": null,
                    "value": "First Choice",
                    "position": 5,
                    "editable": false,
                    "custom": false,
                    "dependent_ids": {},
                    "field_id": "4b603713-058f-43f7-9c8c-f31cec9fc201"
                }
            ],
            "fields": [],
            "regex": {}
        },
        {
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
                            "Hand Tools_1",
                            "Machines_4"
                        ]
                    },
                    "field_id": "65ef4ea6-aa1d-4fc5-bbb5-fb969bd53946"
                },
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
                                    "Screw Driver_2",
                                    "Hammer_3"
                                ]
                            },
                            "field_id": "711804d4-dfc0-4576-bfcd-f7020f0b5f15"
                        },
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
                                },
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
    ],
    "icon_url": "http://localhost.freshservice-dev.com:3000/assets/cdn-ignored/sprites/service-catalog/dell-monitor-new.png",
    "icon_detail": {
        "name": "dell-monitor-new.png",
        "type": "image/png",
        "url": "http://localhost.freshservice-dev.com:3000/assets/cdn-ignored/sprites/service-catalog/dell-monitor-new.png"
    },
    "attachment_mandatory": false
}