export default {
	'partial': {
		"assets": [
			{
				"id": 9,
				"http_code": 404,
				"error": {
					"code": "invalid_id",
					"field": "ids",
					"nested_field": null,
					"http_code": 404,
					"message": "There is no record matching the id: 9"
				},
				"success": false
			},
			{
				"id": 6,
				"success": true,
				"http_code": 204
			}
		],
		"status": "partial"
	},
	'failed': {
		"assets": [
			{
				"id": 0,
				"http_code": 404,
				"error": {
					"code": "invalid_id",
					"field": "ids",
					"nested_field": null,
					"http_code": 404,
					"message": "There is no record matching the id: 9"
				},
				"success": false
			},
			{
				"id": 1,
				"http_code": 404,
				"error": {
					"code": "invalid_id",
					"field": "ids",
					"nested_field": null,
					"http_code": 404,
					"message": "There is no record matching the id: 9"
				},
				"success": false
			},
			{
				"id": 2,
				"http_code": 404,
				"error": {
					"code": "invalid_id",
					"field": "ids",
					"nested_field": null,
					"http_code": 404,
					"message": "There is no record matching the id: 9"
				},
				"success": false
			},
		],
		"status": "failed"
	},
	'success': {
		"assets": [
			{
				"id": 0,
				"success": true,
				"http_code": 204
			}
		],
		"status": "success"
	},
	'restore-success': {
		assets: {
			failed:[],
			succeeded: [{id: 0}]
		}
	},
	'restore-partial': {
		assets: {
			failed:[{id: 3, error: {}}, {id: 4}],
			succeeded: [{id: 1}]
		}
	}
}
