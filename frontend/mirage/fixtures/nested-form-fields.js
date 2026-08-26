import defaultFormFields from 'freshservice/mirage/fixtures/default-form-fields';

export default [
	...defaultFormFields,
	{
		"id": 13,
		"label": "default nested level1",
		"description": "",
		"field_type": "default_category",
		"created_at": "2022-03-10T22:53:33+05:30",
		"updated_at": "2022-03-10T23:05:09+05:30",
		"position": 7,
		"required_for_closure": false,
		"name": "category",
		"default_field": true,
		"required_for_agents": true,
		"customers_can_edit": true,
		"label_for_customers": "nested level1",
		"required_for_customers": false,
		"displayed_to_customers": true,
		"belongs_to_section": false,
		"choices": [
			{
				"id": 41,
				"value": "default category 1",
				"display_id": 69,
				"label": "default category 1",
				"nested_options": [
					{
						"id": 42,
						"value": "default subcategory 1",
						"display_id": 70,
						"label": "default subcategory 1",
						"nested_options": [
							{
								"id": 54,
								"value": "item 1",
								"display_id": 82,
								"label": "item 1",
								"nested_options": [

								]
							}
						]
					}
				]
			},
			{
				"id": 49,
				"value": "default category 2",
				"display_id": 77,
				"label": "default category 2",
				"nested_options": [
					{
						"id": 55,
						"value": "default subcategory 2",
						"display_id": 83,
						"label": "default subcategory 2",
						"nested_options": [

						]
					}
				]
			},
			{
				"id": 56,
				"value": "default category 3",
				"display_id": 84,
				"label": "default category 3",
				"nested_options": [

				]
			}
		],
		"nested_fields": [
			{
				"name": "sub_category",
				"id": 7,
				"label": "default nested level2",
				"label_in_portal": "nested level2",
				"level": 2,
				"description": "",
				"created_at": "2022-03-10T22:53:34+05:30",
				"updated_at": "2022-03-10T22:53:34+05:30",
				"field_id": 29,
				"export_label": "nested level2"
			},
			{
				"name": "item_category",
				"id": 8,
				"label": "default nested level3",
				"label_in_portal": "default nested level3",
				"level": 3,
				"description": "",
				"created_at": "2022-03-10T22:53:34+05:30",
				"updated_at": "2022-03-10T22:53:34+05:30",
				"field_id": 29,
				"export_label": "default nested level3"
			}
		],
		"sections": [

		],
		"export_label": "nested level1",
		"content": null,
		"displayed_to_agents": true
	},
	{
		"id": 14,
		"label": "nested level1",
		"description": "",
		"field_type": "nested_field",
		"created_at": "2022-03-10T22:53:33+05:30",
		"updated_at": "2022-03-10T23:05:09+05:30",
		"position": 7,
		"required_for_closure": false,
		"name": "nested_level1",
		"default_field": false,
		"required_for_agents": true,
		"customers_can_edit": true,
		"label_for_customers": "nested level1",
		"required_for_customers": false,
		"displayed_to_customers": true,
		"belongs_to_section": false,
		"choices": [
			{
				"id": 41,
				"value": "category 1",
				"display_id": 69,
				"label": "category 1",
				"nested_options": [
					{
						"id": 42,
						"value": "subcategory 1",
						"display_id": 70,
						"label": "subcategory 1",
						"nested_options": [
							{
								"id": 54,
								"value": "item 1",
								"display_id": 82,
								"label": "item 1",
								"nested_options": [

								]
							}
						]
					}
				]
			},
			{
				"id": 49,
				"value": "category 2",
				"display_id": 77,
				"label": "category 2",
				"nested_options": [
					{
						"id": 55,
						"value": "subcategory 2",
						"display_id": 83,
						"label": "subcategory 2",
						"nested_options": [

						]
					}
				]
			},
			{
				"id": 56,
				"value": "category 3",
				"display_id": 84,
				"label": "category 3",
				"nested_options": [

				]
			}
		],
		"nested_fields": [
			{
				"name": "nested_level2",
				"id": 7,
				"label": "nested level2",
				"label_in_portal": "nested level2",
				"level": 2,
				"description": "",
				"created_at": "2022-03-10T22:53:34+05:30",
				"updated_at": "2022-03-10T22:53:34+05:30",
				"field_id": 29,
				"export_label": "nested level2"
			},
			{
				"name": "nested_level3",
				"id": 8,
				"label": "nested level3",
				"label_in_portal": "nested level3",
				"level": 3,
				"description": "",
				"created_at": "2022-03-10T22:53:34+05:30",
				"updated_at": "2022-03-10T22:53:34+05:30",
				"field_id": 29,
				"export_label": "nested level3"
			}
		],
		"sections": [

		],
		"export_label": "nested level1",
		"content": null,
		"displayed_to_agents": true
	}
]
