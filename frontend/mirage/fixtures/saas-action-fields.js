export default [ {
	"id": "bccc41b7-de6a-494b-b6ab-32053cac548c",
	"name": "cf_application_name_1",
	"default": false,
	"position": 1,
	"deleted": false,
	"required": true,
	"visible": true,
	"label": "Application Name",
	"placeholder": "",
	"type": 1001,
	"choices": [

	],
	"fields": [

	],
	"field_options": {
		"visible_in_portal": "true"
	},
	"dom_type": "text",
	"column_name": "string_ri_01",
	"custom": true,
	"choices_hash": {

	}
},
{
	"id": "3ebe099c-7c4c-4b2d-9cde-6c5a0ca59d76",
	"name": "cf_app_actions_1",
	"default": false,
	"position": 2,
	"deleted": false,
	"required": true,
	"visible": true,
	"label": "App Actions",
	"placeholder": "",
	"type": 1003,
	"choices": [
		{
			"id": "1",
			"account_id": 1,
			"type": null,
			"internal_name": null,
			"value": "Deprovision User",
			"position": 1,
			"editable": false,
			"custom": false,
			"dependent_ids": {

			},
			"field_id": "3ebe099c-7c4c-4b2d-9cde-6c5a0ca59d76"
		},
		{
			"id": "2",
			"account_id": 1,
			"type": null,
			"internal_name": null,
			"value": "Notify - Low Usage",
			"position": 2,
			"editable": false,
			"custom": false,
			"dependent_ids": {

			},
			"field_id": "3ebe099c-7c4c-4b2d-9cde-6c5a0ca59d76"
		},
		{
			"id": "3",
			"account_id": 1,
			"type": null,
			"internal_name": null,
			"value": "Notify - Compliance Violation",
			"position": 3,
			"editable": false,
			"custom": false,
			"dependent_ids": {

			},
			"field_id": "3ebe099c-7c4c-4b2d-9cde-6c5a0ca59d76"
		},
		{
			"id": "4",
			"account_id": 1,
			"type": null,
			"internal_name": null,
			"value": "Notify - Deprovision User",
			"position": 4,
			"editable": false,
			"custom": false,
			"dependent_ids": {

			},
			"field_id": "3ebe099c-7c4c-4b2d-9cde-6c5a0ca59d76"
		}
	],
	"fields": [

	],
	"field_options": {
		"visible_in_portal": "true"
	},
	"dom_type": "dropdown",
	"column_name": "string_ri_02",
	"custom": true,
	"choices_hash": {
		"1": "Deprovision User",
		"2": "Notify - Low Usage",
		"3": "Notify - Compliance Violation",
		"4": "Notify - Deprovision User"
	}
},
{
	"id": "a77807fb-469c-435e-9a9a-86f8e8ec3156",
	"name": "cf_reason_1",
	"default": false,
	"position": 3,
	"deleted": false,
	"required": false,
	"visible": true,
	"label": "Reason",
	"placeholder": "",
	"type": 1001,
	"choices": [

	],
	"fields": [

	],
	"field_options": {
		"visible_in_portal": "true"
	},
	"dom_type": "text",
	"column_name": "string_ri_03",
	"custom": true,
	"choices_hash": {

	}
},

{
	"id": "50c9bb4e-7751-4b48-b7b7-81fb834a809c",
	"name": "cf_date_1",
	"default": false,
	"position": 6,
	"deleted": false,
	"required": false,
	"visible": true,
	"label": "Date",
	"placeholder": "",
	"type": 1007,
	"choices": [

	],
	"fields": [

	],
	"field_options": {
		"visible_in_agent_portal": "true",
		"pdf": "true",
		"date_only": "true",
		"visible_in_portal": "true",
		"visible_in_public": "false"
	},
	"dom_type": "date",
	"column_name": "datetime_ri_01",
	"custom": true,
	"choices_hash": {

	}
}

];
