export default [{
	"service_id": 2,
	"organisation_id": "244317527061881282",
	"product_name": "freshservice",
	"product_tenant_id": "24241",
	"name": "bo_1_34",
	"prefix": "34",
	"title": "BO 1",
	"description": "BO 1 Description test",
	"version": 1,
	"deleted": false,
	"id": 1000000175,
	"form_options": {
		"searchable_entity": "true",
		"unique_attributes": "name",
		"fs_identity_fields": "bo_text_field",
	},
	"created_time": 1673431712686,
	"updated_time": 1673431712686,
	"fields": [{
		"id": "c0822ceb-f2f2-4fe3-916a-75c1520de622",
		"name": "bo_text_field",
		"label": "BO Text Field",
		"type": "TEXT",
		"position": 6,
		"required": true,
		"editable": true,
		"visible": true,
		"deleted": false,
		"link": null,
		"placeholder": null,
		"hint": null,
		"field_options": {},
		"filterable": true,
		"searchable": true,
		"parent_id": null,
		"choices": []
	}],
	"meta": {
		"total_records_count": 0
	}
}, {
	"service_id": 2,
	"organisation_id": "244317527061881282",
	"product_name": "freshservice",
	"product_tenant_id": "24241",
	"name": "bo_2_title_text_38",
	"prefix": "38",
	"title": "BO 2 title text",
	"description": "BO 2 description test",
	"version": 9,
	"deleted": false,
	"id": 1000000179,
	"form_options": {
		"searchable_entity": "true",
		"fs_identity_fields": "text_field",
		"unique_attributes": "name"
	},
	"created_time": 1673856308842,
	"updated_time": 1673857210683,
	"fields": [
		{
			"id": "628c1cc8-2368-4034-89ea-9eed1b92f7c9",
			"name": "bo_display_id",
			"label": "Record ID",
			"type": "NUMBER",
			"position": 5,
			"required": true,
			"editable": true,
			"visible": false,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {},
			"filterable": true,
			"searchable": true,
			"parent_id": null,
			"choices": []
		},
		{
			"id": "1b0a49c4-a0fa-4744-91f4-6409f2a23c2d",
			"name": "text_field",
			"label": "Text Field",
			"type": "TEXT",
			"position": 6,
			"required": true,
			"editable": true,
			"visible": true,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {},
			"filterable": true,
			"searchable": true,
			"parent_id": null,
			"choices": []
		},
		{
			"id": "e20235b8-e9c9-496f-b01e-bcea64b74797",
			"name": "paragraph_field",
			"label": "Paragraph Field",
			"type": "PARAGRAPH",
			"position": 7,
			"required": true,
			"editable": true,
			"visible": true,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {},
			"filterable": false,
			"searchable": true,
			"parent_id": null,
			"choices": []
		},
		{
			"id": "fd2984e2-eb7c-4b6c-8359-178fe32bcad8",
			"name": "numbers_field",
			"label": "Numbers Field",
			"type": "NUMBER",
			"position": 8,
			"required": false,
			"editable": true,
			"visible": true,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {},
			"filterable": true,
			"searchable": true,
			"parent_id": null,
			"choices": []
		},
		{
			"id": "674f3efb-4a33-4abb-80f9-89f74b1dda60",
			"name": "date_field",
			"label": "Date Field",
			"type": "DATE",
			"position": 9,
			"required": true,
			"editable": true,
			"visible": true,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {},
			"filterable": true,
			"searchable": true,
			"parent_id": null,
			"choices": []
		},
		{
			"id": "fa2c9c3e-f2ba-4be2-a927-872e0df1c856",
			"name": "date_time_field",
			"label": "Date Time Field",
			"type": "DATE_TIME",
			"position": 10,
			"required": true,
			"editable": true,
			"visible": true,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {},
			"filterable": true,
			"searchable": true,
			"parent_id": null,
			"choices": []
		},
		{
			"id": "6ffb05b8-8b86-4210-a8d4-5dd3f3cf7cd6",
			"name": "lookup_field",
			"label": "Lookup Field",
			"type": "AUTO_COMPLETE",
			"position": 11,
			"required": true,
			"editable": true,
			"visible": true,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {
				"field_type": "1",
				"source_id": "2"
			},
			"filterable": true,
			"searchable": true,
			"parent_id": null,
			"choices": [],
			"meta": {
				"source_name": "agent",
				"is_custom": false
			}
		},
		{
			"id": "6ffb05b8-8b86-4210-a8d4-5dd3f3cf7cac",
			"name": "lookup_field_with_bo",
			"label": "Lookup Field With BO",
			"type": "AUTO_COMPLETE",
			"position": 13,
			"required": true,
			"editable": true,
			"visible": true,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {
				"custom_object_id": "2",
				"field_type": "1",
				"source_id": "-1"
			},
			"filterable": true,
			"searchable": true,
			"parent_id": null,
			"choices": [],
			"meta": {
				"source_name": "custom_object",
				"is_custom": false
			}
		},
		{
			"id": "e194bcce-1a1f-44d0-80f8-4b7bdbbc13c3",
			"name": "dropdown_field_1",
			"label": "Dropdown Field 1",
			"type": "SECTION",
			"position": 12,
			"required": false,
			"editable": false,
			"visible": true,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {
				"field_id": "1000159860",
				"source_id": "0",
				"field_type": "3"
			},
			"filterable": false,
			"searchable": false,
			"parent_id": null,
			"choices": [
				{
					"id": 79,
					"value": "category level 1",
					"nested_options": [
						{
							"id": 80,
							"value": "category level 2",
							"nested_options": [
								{
									"id": 147,
									"value": "category level 3"
								}
							]
						}
					]
				}
			],
			"fields": [
				{
					"id": "6d9f686f-118e-48b7-8127-59dcf29c5526",
					"name": "dropdown_field_1_dd1",
					"label": "Dropdown Field 1_dd1",
					"type": "AUTO_COMPLETE",
					"position": 1,
					"required": true,
					"editable": true,
					"visible": true,
					"deleted": false,
					"link": null,
					"placeholder": null,
					"hint": null,
					"field_options": {},
					"filterable": true,
					"searchable": true,
					"parent_id": "e194bcce-1a1f-44d0-80f8-4b7bdbbc13c3",
					"choices": []
				},
				{
					"id": "3a21b351-6b05-4c53-974e-b716b7c27908",
					"name": "dropdown_field_1_dd2",
					"label": "Dropdown Field 1_dd2",
					"type": "AUTO_COMPLETE",
					"position": 2,
					"required": false,
					"editable": true,
					"visible": true,
					"deleted": false,
					"link": null,
					"placeholder": null,
					"hint": null,
					"field_options": {},
					"filterable": true,
					"searchable": true,
					"parent_id": "e194bcce-1a1f-44d0-80f8-4b7bdbbc13c3",
					"choices": []
				},
				{
					"id": "40ba476f-c6e7-4a7a-a0f7-d31808772978",
					"name": "dropdown_field_1_dd3",
					"label": "Dropdown Field 1_dd3",
					"type": "AUTO_COMPLETE",
					"position": 3,
					"required": false,
					"editable": true,
					"visible": true,
					"deleted": false,
					"link": null,
					"placeholder": null,
					"hint": null,
					"field_options": {},
					"filterable": true,
					"searchable": true,
					"parent_id": "e194bcce-1a1f-44d0-80f8-4b7bdbbc13c3",
					"choices": []
				}
			],
			"meta": {
				"source_name": "ticket",
				"field_name": "single value field",
				"dep_dd_label": {
					"level1": "single value field",
					"level2": "single value field 1",
					"level3": "single value field 2"
				},
				"dep_dd_name": {
					"level1": "single_value_field_24241",
					"level2": "single_value_field_1_24241",
					"level3": "single_value_field_2_24241"
				}
			}
		},
		{
			"id": "22c76386-491c-4b09-b2f3-281348123cc8",
			"name": "dropdown_field_2",
			"label": "Dropdown Field 2",
			"type": "AUTO_COMPLETE",
			"position": 13,
			"required": true,
			"editable": true,
			"visible": true,
			"deleted": false,
			"link": null,
			"placeholder": null,
			"hint": null,
			"field_options": {
				"field_id": "1000234173",
				"catalog_item_id": "1000172546",
				"source_id": "5",
				"field_type": "2"
			},
			"filterable": true,
			"searchable": true,
			"parent_id": null,
			"choices": [
				{
					"id": "4 GB",
					"value": "4 GB"
				},
				{
					"id": "8 GB",
					"value": "8 GB"
				}
			],
			"meta": {
				"source_name": "service_item",
				"field_name": "Memory",
				"is_custom": true
			}
		},
		{
			"name": "location_field",
			"label": "Location Field",
			"required": true,
			"type": "AUTO_COMPLETE",
			"filterable": true,
			"visible": true,
			"editable": true,
			"searchable": true,
			"deleted": false,
			"field_options": {
				"field_type": "1",
				"source_id": "6"
			},
			"id": "3275ffc6-5ed3-4ef9-92c7-517514d93218",
			"position": 15,
			"link": null,
			"placeholder": null,
			"hint": null,
			"parent_id": null,
			"choices": [
				{
					"data": "America",
					"metadata": {
						"id": 1000189544,
						"level": 0,
						"name": "America"
					},
					"children": [
						{
							"data": "Canada",
							"metadata": {
								"id": 1000189548,
								"level": 1,
								"name": "Canada"
							},
							"children": []
						},
						{
							"data": "US",
							"metadata": {
								"id": 1000189549,
								"level": 1,
								"name": "US"
							},
							"children": []
						}
					]
				},
				{
					"data": "Asia",
					"metadata": {
						"id": 1000189546,
						"level": 0,
						"name": "Asia"
					},
					"children": [
						{
							"data": "China",
							"metadata": {
								"id": 1000189555,
								"level": 1,
								"name": "China"
							},
							"children": []
						},
						{
							"data": "India",
							"metadata": {
								"id": 1000189554,
								"level": 1,
								"name": "India"
							},
							"children": [
								{
									"data": "Chennai",
									"metadata": {
										"id": 1000210981,
										"level": 2,
										"name": "Chennai"
									},
									"children": []
								}
							]
						},
						{
							"data": "Japan",
							"metadata": {
								"id": 1000189556,
								"level": 1,
								"name": "Japan"
							},
							"children": []
						}
					]
				},
				{
					"data": "Australia",
					"metadata": {
						"id": 1000189547,
						"level": 0,
						"name": "Australia"
					},
					"children": []
				},
			],
			"meta": {
				"source_name": "location",
				"is_custom": false
			}
		}
	],
	"meta": {
		"total_records_count": 0
	}
}]
