export default [{
	"id": 1,
	"value": "Development",
	"workspace": {
			"id": 1,
			"name": "Global",
			"state": "active"
	}
	},
	{
		"id": 2,
		"value": "HR",
		"workspace": {
				"id": 2,
				"name": "Client 1",
				"state": "active"
		}
	},
	{
		// for testing component with email address
		"id": 3,
		"value": "DUMMY_TEST",
		"email": "dummy@sample.com",
		"workspaces": [{
				"id": 2,
				"name": "Client 2",
				"state": "active"
		}]
	},
	{
		// for testing component with phone number
		"id": 4,
		"value": "DUMMY_TEST_2",
		"phone": "+092019302930",
		"belongs_to_workspaces": [{
				"id": 2,
				"name": "Client 3",
				"state": "active"
		}]
	},
	{
		// for testing component with phone number
		"id": 5,
		"value": "DUMMY_TEST_3",
		"workspace": {
				"id": 2,
				"name": "Client 4",
				"state": "inactive"
		}
	}
];
