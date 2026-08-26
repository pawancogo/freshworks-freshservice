export default {
	"partialFailures": {
		"applications": {
			"succeeded": [
				{
					"additional_data": {},
					"user_count": 0,
					"installation_count": 0,
					"id": 44,
					"name": "Xyz",
					"description": null
				}
			],
			"failed": [
				{
					"id": 45,
					"errors": {
						"id": "application_ignore_status_change_restricted"
					},
					"error_options": {
						"id": {
							"id": "45",
							"code": "application_ignore_status_change_restricted"
						}
					}
				}
			]
		}
	},
	"failures": {
		"applications": {
			"succeeded": [],
			"failed": [
				{
					"id": 45,
					"errors": {
						"id": "application_ignore_status_change_restricted"
					},
					"error_options": {
						"id": {
							"id": "45",
							"code": "application_ignore_status_change_restricted"
						}
					}
				},
				{
					"id": 47,
					"errors": {
						"id": "invalid_id"
					},
					"error_options": {
						"id": {
							"id": "47",
							"code": "invalid_id"
						}
					}
				}
			]
		}
	}
};
