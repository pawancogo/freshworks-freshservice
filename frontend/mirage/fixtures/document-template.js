export default [
	{
		id: 1,
		name: 'Verification letter',
		description: 'This is a verification letter',
		state: 'active',
		workspaceId: 8,
		placeholders: [
			'{{current.date}}',
			'{{bank_address}}',
			'{{employee.name}}',
			'{{employee.salary}}',
			'{{purpose}}'
		],
		form: {
			fields: [
				{
					"id": "1",
					"label": "current.date",
					"required": true,
					"type": "text",
					"position": 1,
					"choices": [],
					"field_options": {},
					"deleted_choice_ids": []
				},
				{
					"id": "2",
					"label": "bank_address",
					"required": true,
					"type": "text",
					"position": 2,
					"choices": [],
					"field_options": {},
					"deleted_choice_ids": []
				},
				{
					"id": "3",
					"label": "employee.name",
					"required": true,
					"type": "dropdown",
					"position": 3,
					"choices": [
						{
							"id": "1",
							"value": "John Doe",
							"position": 1
						},
						{
							"id": "2",
							"value": "Jane Doe",
							"position": 2
						}
					],
					"field_options": {},
					"deleted_choice_ids": []
				},
				{
					"id": "4",
					"label": "employee.salary",
					"required": true,
					"type": "text",
					"position": 4,
					"choices": [],
					"field_options": {},
					"deleted_choice_ids": []
				},
				{
					"id": "5",
					"label": "purpose",
					"required": true,
					"type": "lookup",
					"position": 5,
					"choices": [],
					"field_options": {
						"data_source": "1",
						"link": "/lookup_choices"
					},
					"deleted_choice_ids": []
				}
			],
			deleted_field_ids: []
		},
		config: null,
		deleteDocumentsOnTicketDelete: true
	}
];
