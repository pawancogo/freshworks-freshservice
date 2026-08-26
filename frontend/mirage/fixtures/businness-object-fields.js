export default {
	"dropdown": [
		{
			"id": 0,
			"name": "ticket",
			"label": "Ticket",
			"fields": [
				{
					"id": 1000159860,
					"name": "single_value_field_24241",
					"label": "single value field",
					"is_dependent_field": true,
					"is_custom": true,
					"is_category_dep_dd": false
				},
				{
					"id": 1000157599,
					"name": "category",
					"label": "Category",
					"is_dependent_field": true,
					"is_custom": false,
					"is_category_dep_dd": true
				},
				{
					"id": 1000160369,
					"name": "custom_dependent_field_l1_24241",
					"label": "Custom Dependent Field L1",
					"is_dependent_field": true,
					"is_custom": true,
					"is_category_dep_dd": false
				},
				{
					"id": 1000144297,
					"name": "ticket_type",
					"label": "Type",
					"is_dependent_field": false,
					"is_custom": false,
					"is_category_dep_dd": false
				},
			]
		},
		{
			"id": 1,
			"name": "problem",
			"label": "Problem",
			"fields": [
				{
					"id": 1000461118,
					"name": "dep1_24241",
					"label": "dep1",
					"is_dependent_field": true,
					"is_custom": true,
					"is_category_dep_dd": false
				},
				{
					"id": 1000461121,
					"name": "drpdwn_24241",
					"label": "drpdwn",
					"is_dependent_field": false,
					"is_custom": true,
					"is_category_dep_dd": false
				}
			]
		},
		{
			"id": 2,
			"name": "change",
			"label": "Change",
			"fields": [
				{
					"id": 1000397167,
					"name": "status",
					"label": "Status",
					"is_dependent_field": false,
					"is_custom": false,
					"is_category_dep_dd": false
				},
				{
					"id": 1000397168,
					"name": "priority",
					"label": "Priority",
					"is_dependent_field": false,
					"is_custom": false,
					"is_category_dep_dd": false
				}
			]
		},
		{
			"id": 3,
			"name": "release",
			"label": "Release",
			"fields": [
				{
					"id": 1000397179,
					"name": "status",
					"label": "Status",
					"is_dependent_field": false,
					"is_custom": false,
					"is_category_dep_dd": false
				},
				{
					"id": 1000397180,
					"name": "priority",
					"label": "Priority",
					"is_dependent_field": false,
					"is_custom": false,
					"is_category_dep_dd": false
				}
			]
		},
		{
			"id": 4,
			"name": "requester",
			"label": "Requester",
			"fields": [
				{
					"id": 1000176524,
					"name": "time_zone",
					"label": "Time Zone"
				},
				{
					"id": 1000176525,
					"name": "language",
					"label": "Language"
				}
			]
		},
		{
			"id": 5,
			"name": "service_item",
			"label": "Service items",
			"catalog_items": [
				{
					"id": 1000172546,
					"label": "Office Desktop"
				},
				{
					"id": 1000172547,
					"label": "Windows Laptop"
				},
			]
		}
	],
	"lookup": [
		{
			"groupName": "standard_objects",
			"options": [
				{
					"id": 0,
					"name": "asset",
					"label": "Assets"
				},
				{
					"id": 1,
					"name": "requester",
					"label": "Requesters"
				}
			]
		},
		{
			"groupName": "custom_objects",
			"options": [
				{
					"id": 1000000094,
					"label": "dsfdsf",
					"source_id": -1
				},
				{
					"id": 1000000140,
					"label": "test",
					"source_id": -1
				},
				{
					"id": 2,
					"lego_id": 33958067,
					"label": "sample",
					"source_id": -1
				  }
			]
		}
	]
}
