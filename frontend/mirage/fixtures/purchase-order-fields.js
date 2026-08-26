export default [
	{
		"id": "0b124c95a0bdd5e9875c04aa62033b2845a7",
		"name": "name",
		"default": true,
		"position": 1,
		"deleted": false,
		"required": true,
		"label": "Order name",
		"placeholder": "Enter order name",
		"type": 1001,
		"choices": [],
		"fields": [],
		"field_options": {
			"pdf": "false"
		},
		"dom_type": "text",
		"custom": false
	},
	{
		"id": "6b465cb7-c9db-4a00-902c-ba5a99635d15",
		"name": "po_number",
		"default": true,
		"position": 2,
		"deleted": false,
		"required": true,
		"label": "Order number",
		"placeholder": "Enter order number",
		"type": 1001,
		"choices": [],
		"fields": [],
		"field_options": {
			"pdf": "true"
		},
		"dom_type": "text",
		"custom": false
	},
	{
		"id": "7c8dbed29033a1bad7a4faa6548cadcb4419",
		"name": "vendor_id",
		"default": true,
		"position": 3,
		"deleted": false,
		"required": true,
		"label": "Vendor",
		"placeholder": "Select vendor to display details",
		"type": 1003,
		"choices": [],
		"fields": [],
		"field_options": {
			"pdf": "true"
		},
		"dom_type": "dropdown_blank",
		"custom": false
	},
	{
		"id": "9afc6e2a39a38bcfc8a61cd4ad3137237f04",
		"name": "currency_code",
		"default": true,
		"position": 4,
		"deleted": false,
		"required": true,
		"label": "Currency",
		"placeholder": "Select currency",
		"type": 1003,
		"choices": [],
		"fields": [],
		"field_options": {
			"pdf": "false"
		},
		"dom_type": "dropdown_blank",
		"custom": false
	},
	{
		"id": "26fa97b3-b1d7-49af-afd3-94ae656f52b7",
		"name": "department_id",
		"default": true,
		"position": 5,
		"deleted": false,
		"required": false,
		"label": "Company",
		"placeholder": "Select Company",
		"type": 1003,
		"choices": [],
		"fields": [],
		"field_options": {
			"pdf": "false"
		},
		"dom_type": "dropdown_blank",
		"custom": false
	},
	{
		"id": "c3cd0ee12c55ec2f61f7734ea8b508844bb5",
		"name": "expected_delivery_date",
		"default": true,
		"position": 6,
		"deleted": false,
		"required": false,
		"label": "Expected delivery date",
		"placeholder": "",
		"type": 1018,
		"choices": [],
		"fields": [],
		"field_options": {
			"pdf": "true"
		},
		"dom_type": "date",
		"custom": false
	},
	{
		"id": "38bb1a9d09c627904daf4161968e6ccd8559",
		"name": "shipping_address",
		"default": true,
		"position": 7,
		"deleted": false,
		"required": true,
		"label": "Shipping billing dddress",
		"placeholder": "Enter location details",
		"type": 1001,
		"choices": [],
		"fields": [],
		"field_options": {
			"pdf": "true"
		},
		"dom_type": "text",
		"custom": false
	},
	{
		"id": "00da7bf1c83f7cdc692a67216f14529b4936",
		"name": "terms_and_conditions",
		"default": false,
		"position": 8,
		"deleted": false,
		"required": false,
		"label": "Terms And Conditions",
		"placeholder": "",
		"type": 1008,
		"choices": [],
		"fields": [],
		"field_options": {
			"pdf": "true"
		},
		"dom_type": "paragraph",
		"custom": true
	},
	{
		"id": "cc830569-67be-42ec-a672-be889aa5114a",
		"name": "count",
		"default": false,
		"position": 9,
		"deleted": false,
		"required": false,
		"label": "Count",
		"placeholder": "Enter the day count",
		"type": 1004,
		"choices": [],
		"fields": [],
		"field_options": {
			"pdf": "true"
		},
		"dom_type": "number",
		"custom": true
	},
	{
		"id": "7c8dbed29033a1bad7a4faa6548cadcb4420",
		"name": "country",
		"default": true,
		"position": 10,
		"deleted": false,
		"required": false,
		"label": "Country",
		"placeholder": "Select custom dropdown field",
		"type": 1003,
		"choices": [{ "id": 0, "value": "India" }],
		"fields": [],
		"field_options": {
			"pdf": "true"
		},
		"dom_type": "dropdown_blank",
		"custom": true
	},
	{
		"id": "7c8dbed29033a1bad7a4faa6548cadcb4421",
		"name": "workspace_id",
		"default": true,
		"position": 11,
		"deleted": false,
		"required": false,
		"label": "Workspace",
		"placeholder": "Select workspace",
		"type": 1003,
		"choices": [],
		"fields": [],
		"field_options": {
				"pdf": "true"
		},
		"dom_type": "dropdown_blank",
		"custom": true
	}
]
