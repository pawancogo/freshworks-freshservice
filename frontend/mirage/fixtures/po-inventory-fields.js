export default {
	hardwares: [
		{
			"field_header": "General",
			"fields": [
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "name",
					"label": "Display Name",
					"required": true,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "asset_tag",
					"label": "Asset Tag",
					"required": false,
					"is_unique": true,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "asset_type_id",
					"label": "Asset Type",
					"required": true,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "impact",
					"label": "Impact",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "string",
					"default_field": true,
					"choices": [
						{
							"label": "Low",
							"value": "low"
						},
						{
							"label": "Medium",
							"value": "medium"
						},
						{
							"label": "High",
							"value": "high"
						}
					]
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "description",
					"label": "Description",
					"required": false,
					"is_unique": false,
					"field_type": "paragraph",
					"data_type": "text",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "end_of_life",
					"label": "End of Life",
					"required": false,
					"is_unique": false,
					"field_type": "date_only",
					"data_type": "datetime",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "usage_type",
					"label": "Usage Type",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "string",
					"default_field": true,
					"choices": [
						{
							"label": "Permanent",
							"value": "permanent"
						},
						{
							"label": "Loaner",
							"value": "loaner"
						}
					]
				}
			]
		},
		{
			"field_header": "Assignment",
			"fields": [
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "location_id",
					"label": "Location",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "department_id",
					"label": "Company",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "agent_id",
					"label": "Managed By",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "user_id",
					"label": "Used by",
					"required": true,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "assigned_on",
					"label": "Assigned on",
					"required": false,
					"is_unique": false,
					"field_type": "date",
					"data_type": "datetime",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "group_id",
					"label": "Group",
					"required": true,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				}
			]
		},
		{
			"field_header": "Hardware",
			"fields": [
				{
					"id": 1002404200,
					"created_at": "2022-08-12T12:50:10+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "chkbox_1000723807",
					"label": "chkbox",
					"required": false,
					"is_unique": false,
					"field_type": "checkbox",
					"data_type": "boolean",
					"default_field": false
				},
				{
					"id": 1001360989,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "product_1000723807",
					"label": "Product",
					"required": true,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": 1001360990,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "vendor_1000723807",
					"label": "Vendor",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": 1001360992,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "warranty_1000723807",
					"label": "Warranty",
					"required": false,
					"is_unique": false,
					"field_type": "integer",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": 1001360993,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "acquisition_date_1000723807",
					"label": "Acquisition Date",
					"required": false,
					"is_unique": false,
					"field_type": "date",
					"data_type": "datetime",
					"default_field": true
				},
				{
					"id": 1001360994,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "warranty_expiry_date_1000723807",
					"label": "Warranty Expiry Date",
					"required": false,
					"is_unique": false,
					"field_type": "date",
					"data_type": "datetime",
					"default_field": true
				},
				{
					"id": 1001360995,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "domain_1000723807",
					"label": "Domain",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": 1001360996,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "asset_state_1000723807",
					"label": "Asset State",
					"required": true,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "string",
					"default_field": true,
					"choices": [
						{
							"label": "In Stock",
							"value": "4"
						},
						{
							"label": "In Transit",
							"value": "3"
						},
						{
							"label": "In Use",
							"value": "1"
						},
						{
							"label": "Missing",
							"value": "2"
						},
						{
							"label": "Reserved",
							"value": "6"
						},
						{
							"label": "Retired",
							"value": "5"
						}
					]
				},
				{
					"id": 1001360998,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "serial_number_1000723807",
					"label": "Serial Number",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": 1001360999,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "last_audit_date_1000723807",
					"label": "Last Audit Date",
					"required": false,
					"is_unique": false,
					"field_type": "date",
					"data_type": "datetime",
					"default_field": true
				},
				{
					"id": 1002404584,
					"created_at": "2022-10-31T23:04:42+11:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "pallet_id_1000723807",
					"label": "Pallet ID",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": false
				},
				{
					"id": 1002404585,
					"created_at": "2022-10-31T23:04:42+11:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "operator_1000723807",
					"label": "Operator",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": false
				},
				{
					"id": 1002404586,
					"created_at": "2022-10-31T23:04:42+11:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "warehouse_id_1000723807",
					"label": "Warehouse ID",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": false
				},
				{
					"id": 1002404587,
					"created_at": "2022-10-31T23:04:42+11:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "workspace",
					"label": "Workspace",
					"required": true,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "string",
					"default_field": true
				},
				{
                    "id": 1002404689,
                    "created_at": "2025-04-07T13:15:55+05:30",
                    "updated_at": "2025-04-07T13:55:29+05:30",
                    "asset_type_id": 1000723807,
                    "name": "lf_lookup_of_location_3",
                    "label": "lookup of location",
                    "required": true,
                    "is_unique": false,
                    "field_type": "lookup",
                    "data_type": "integer",
                    "default_field": false,
                    "lookup_config": {
                        "data_source": 1,
                        "bo_id": null,
                        "condition_fields": [],
                        "link": "/lookup_choices?field_name=lf_lookup_of_location_3&module=asset"
                    }
                }
			]
		},
		{
			"field_header": "Cost",
			"fields": [
				{
					"id": 1001360991,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2022-10-31T23:04:42+11:00",
					"asset_type_id": 1000723807,
					"name": "cost_1000723807",
					"label": "Cost",
					"required": true,
					"is_unique": false,
					"field_type": "number",
					"data_type": "decimal",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "depreciation_id",
					"label": "Depreciation Type",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "salvage",
					"label": "Salvage",
					"required": false,
					"is_unique": false,
					"field_type": "number",
					"data_type": "decimal",
					"default_field": true
				}
			]
		},
		{
			"field_header": "Computer",
			"fields": [
				{
					"id": 1001361021,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "os_1000723813",
					"label": "OS",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "string",
					"default_field": true,
					"choices": [
						{
							"label": "macOS",
							"value": "macOS"
						},
						{
							"label": "Windows",
							"value": "Windows"
						},
						{
							"label": "Linux",
							"value": "Linux"
						},
						{
							"label": "Mac",
							"value": "Mac"
						},
						{
							"label": "Solaris",
							"value": "Solaris"
						},
						{
							"label": "Aix",
							"value": "Aix"
						},
						{
							"label": "Mac OS X",
							"value": "Mac OS X"
						}
					]
				},
				{
					"id": 1001361022,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "os_version_1000723813",
					"label": "OS Version",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": 1001361023,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "os_service_pack_1000723813",
					"label": "OS Service Pack",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": 1001361024,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "memory_1000723813",
					"label": "Memory(GB)",
					"required": false,
					"is_unique": false,
					"field_type": "bigint",
					"data_type": "decimal",
					"default_field": true
				},
				{
					"id": 1001361025,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "disk_space_1000723813",
					"label": "Disk Space(GB)",
					"required": false,
					"is_unique": false,
					"field_type": "bigint",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": 1001361026,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "cpu_speed_1000723813",
					"label": "CPU Speed(GHz)",
					"required": false,
					"is_unique": false,
					"field_type": "number",
					"data_type": "decimal",
					"default_field": true
				},
				{
					"id": 1001361027,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "cpu_core_count_1000723813",
					"label": "CPU Core Count",
					"required": false,
					"is_unique": false,
					"field_type": "integer",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": 1001361028,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "mac_address_1000723813",
					"label": "MAC Address",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": 1001361029,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "uuid_1000723813",
					"label": "UUID",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": 1001361030,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723813,
					"name": "hostname_1000723813",
					"label": "Hostname",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": 1001846778,
					"created_at": "2018-07-20T16:59:22+10:00",
					"updated_at": "2018-07-20T16:59:22+10:00",
					"asset_type_id": 1000723813,
					"name": "computer_ip_address_1000723813",
					"label": "IP Address",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": 1001846779,
					"created_at": "2018-07-20T16:59:22+10:00",
					"updated_at": "2018-07-20T16:59:22+10:00",
					"asset_type_id": 1000723813,
					"name": "last_login_by_1000723813",
					"label": "Last login by",
					"required": false,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				}
			]
		},
		{
			"field_header": "Laptop",
			"fields": []
		}
	],
	consumables: [
		{
			"field_header": "General",
			"fields": [
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "name",
					"label": "Display Name",
					"required": true,
					"is_unique": false,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "asset_tag",
					"label": "Asset Tag",
					"required": false,
					"is_unique": true,
					"field_type": "text",
					"data_type": "string",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "asset_type_id",
					"label": "Asset Type",
					"required": true,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "impact",
					"label": "Impact",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "string",
					"default_field": true,
					"choices": [
						{
							"label": "Low",
							"value": "low"
						},
						{
							"label": "Medium",
							"value": "medium"
						},
						{
							"label": "High",
							"value": "high"
						}
					]
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "description",
					"label": "Description",
					"required": false,
					"is_unique": false,
					"field_type": "paragraph",
					"data_type": "text",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "end_of_life",
					"label": "End of Life",
					"required": false,
					"is_unique": false,
					"field_type": "date_only",
					"data_type": "datetime",
					"default_field": true
				}
			]
		},
		{
			"field_header": "Assignment",
			"fields": [
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "location_id",
					"label": "Location",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "department_id",
					"label": "Company",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "agent_id",
					"label": "Managed By",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "user_id",
					"label": "Used by",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "assigned_on",
					"label": "Assigned on",
					"required": false,
					"is_unique": false,
					"field_type": "date",
					"data_type": "datetime",
					"default_field": true
				},
				{
					"id": null,
					"created_at": null,
					"updated_at": null,
					"asset_type_id": null,
					"name": "group_id",
					"label": "Group",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				}
			]
		},
		{
			"field_header": "Consumable",
			"fields": [
				{
					"id": 1001361014,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723809,
					"name": "product_1000723809",
					"label": "Product",
					"required": true,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": 1001361015,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723809,
					"name": "vendor_1000723809",
					"label": "Vendor",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": 1001361016,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723809,
					"name": "state_1000723809",
					"label": "State",
					"required": false,
					"is_unique": false,
					"field_type": "dropdown",
					"data_type": "string",
					"default_field": true,
					"choices": [
						{
							"label": "In Use",
							"value": "In Use"
						},
						{
							"label": "Missing",
							"value": "Missing"
						},
						{
							"label": "In Stock",
							"value": "In Stock"
						}
					]
				},
				{
					"id": 1001361017,
					"created_at": "2015-05-27T19:57:36+10:00",
					"updated_at": "2015-05-27T19:57:36+10:00",
					"asset_type_id": 1000723809,
					"name": "quantity_1000723809",
					"label": "Quantity",
					"required": false,
					"is_unique": false,
					"field_type": "integer",
					"data_type": "integer",
					"default_field": true
				},
				{
					"id": 1001848101,
					"created_at": "2020-10-22T21:32:28+11:00",
					"updated_at": "2020-10-22T21:32:28+11:00",
					"asset_type_id": 1000723809,
					"name": "level_1_1000723809",
					"label": "Level 1",
					"required": false,
					"is_unique": false,
					"field_type": "nested_field",
					"data_type": "string",
					"default_field": false,
					"choices": [
						{
							"id": "category 1",
							"value": "category 1",
							"nested_options": [
								{
									"id": "subcategory 1",
									"value": "subcategory 1",
									"nested_options": [
										{
											"id": "item 1",
											"value": "item 1"
										},
										{
											"id": "item 2",
											"value": "item 2"
										}
									]
								},
								{
									"id": "subcategory 2",
									"value": "subcategory 2",
									"nested_options": [
										{
											"id": "item 1",
											"value": "item 1"
										},
										{
											"id": "item 2",
											"value": "item 2"
										}
									]
								},
								{
									"id": "subcategory 3",
									"value": "subcategory 3",
									"nested_options": []
								}
							]
						},
						{
							"id": "category 2",
							"value": "category 2",
							"nested_options": [
								{
									"id": "subcategory 1",
									"value": "subcategory 1",
									"nested_options": [
										{
											"id": "item 1",
											"value": "item 1"
										},
										{
											"id": "item 2",
											"value": "item 2"
										}
									]
								}
							]
						}
					],
					"levels": [
						{
							"created_at": "2020-10-22T21:32:28+11:00",
							"updated_at": "2020-10-22T21:32:28+11:00",
							"name": "level_2_1001848101",
							"label": "Level 2",
							"level": 2
						},
						{
							"created_at": "2020-10-22T21:32:28+11:00",
							"updated_at": "2020-10-22T21:32:28+11:00",
							"name": "level_3_1001848101",
							"label": "Level 3",
							"level": 3
						}
					]
				},
				{
					"id": 1001848102,
					"created_at": "2020-10-22T21:32:28+11:00",
					"updated_at": "2020-10-22T21:32:28+11:00",
					"asset_type_id": 1000723809,
					"name": "date_field_1000723809",
					"label": "Date field",
					"required": false,
					"is_unique": false,
					"field_type": "date",
					"data_type": "datetime",
					"default_field": false
				}
			]
		}
	]
};
