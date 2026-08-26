import { DEFAULT_WIDGETS, 
	DEFAULT_JOURNEY_ACTIVITIES_WIDGETS, 
	CUSTOM_JOURNEY_ACTIVITIES_WIDGETS 
 } from 'freshservice/mirage/fixtures/dashboard/widget-config';

export default [
	{
		'id': 1000004107,
		'created_at': '2020-05-05T16:28:56+10:00',
		'updated_at': '2020-05-05T16:28:56+10:00',
		'is_shared': false,
		'name': 'My Dashboard',
		'visibility': null,
		'last_modified_since': 1680677351,
		'loaded_at': 1680677351,
		'widgets': DEFAULT_WIDGETS,
	},
	{
		'id': 1000009999,
		'created_at': '2020-05-05T16:28:56+10:00',
		'updated_at': '2020-05-05T16:28:56+10:00',
		'is_shared': true,
		'name': 'ESM Enhancements Dashboard',
		'last_modified_since': 1680677351,
		'loaded_at': 1680677351,
		'widgets': [],
		'visibility': {workspace_id: 8, visibility:4}
	},
	{
		'id': 10000045654,
		'created_at': '2020-05-05T16:28:56+10:00',
		'updated_at': '2020-05-05T16:28:56+10:00',
		'is_shared': true,
		'name': 'ESM Enhancements Dashboard 1',
		'last_modified_since': 1680677351,
		'loaded_at': 1680677351,
		'widgets': [],
		'visibility': {workspace_id: 23, visibility:4}
	},
	{
		'id': 100078999,
		'created_at': '2023-04-05T16:49:11+10:00',
		'updated_at': '2023-04-05T16:49:11+10:00',
		'is_shared': true,
		'name': 'Groups Visibility Dashboard',
		'last_modified_since': 1680677351,
		'loaded_at': 1680677351,
		'widgets': [],
		'visibility': {group_id: 4, visibility:2}
	},
	{
		'id': 1000008006,
		'created_at': '2023-04-05T16:49:11+10:00',
		'updated_at': '2023-04-05T16:49:11+10:00',
		'is_shared': true,
		'name': 'Problem',
		'last_modified_since': 1680677351,
		'loaded_at': 1680677351,
		'visibility': {
			'group_id': null, 'visibility': 3
		},
		'widgets': [],
	}, {
		'id': 1000008007,
		'created_at': '2023-04-05T16:49:11+10:00',
		'updated_at': '2023-04-05T16:49:11+10:00',
		'is_shared': true,
		'name': 'Secret',
		'updated_by_id': 1001109911,
		'last_modified_since': 1680677351,
		'loaded_at': 1680677351,
		'visibility': {
			'group_id': null, 'visibility': 3
		},
		'widgets': DEFAULT_WIDGETS,
	}, {
		'id': 1000008008,
		'created_at': '2023-04-05T16:49:11+10:00',
		'updated_at': '2023-04-05T16:49:11+10:00',
		'is_shared': true,
		'name': 'Secret 1',
		'updated_by_id': 1001109911,
		'last_modified_since': 1680677351,
		'loaded_at': 1680677351,
		'visibility': {
			'group_id': null, 'visibility': 3
		},
		'widgets': [
			{
				'id': 1000092231,
				'module_type': 3,
				'name': 'Overdue Problems',
				'active': true,
				'type': 0,
				'x': 0,
				'y': 0,
				'height': 1,
				'width': 1,
				'config_data': {
					'filter_id': 'overdue',
					'threshold_min': 3
				}
			},
			{
				'id': 1000092230,
				'module_type': 3,
				'name': 'Unresolved Problems by Priority',
				'active': true,
				'type': 5,
				'x': 0,
				'y': 1,
				'height': 3,
				'width': 2,
				'config_data': {
					'filter_id': 'unresolved',
					'category': 'priority'
				}
			}
		],
	},
	{
		'id': 1000008010,
		'created_at': '2023-04-05T16:49:11+10:00',
		'updated_at': '2023-04-05T16:49:11+10:00',
		'is_shared': true,
		'name': 'Secret 1',
		'updated_by_id': 1001109911,
		'last_modified_since': 1680677351,
		'loaded_at': 1680677351,
		'visibility': {
			'group_id': null, 'visibility': 3
		},
		'widgets': [
			{
				'id': 1000092236,
				'module_type': 4,
				'name': 'Overdue Releases',
				'active': true,
				'type': 0,
				'x': 0,
				'y': 0,
				'height': 1,
				'width': 1,
				'config_data': {
					'filter_id': 'overdue',
					'threshold_min': 3
				}
			},
			{
				'id': 1000092235,
				'module_type': 4,
				'name': 'Unresolved Releases by Priority',
				'active': true,
				'type': 5,
				'x': 0,
				'y': 1,
				'height': 3,
				'width': 2,
				'config_data': {
					'filter_id': 'unresolved',
					'category': 'priority'
				}
			}
		],
	},
	{
		"id": 2501,
		"created_at": "2026-02-19T14:56:01+05:30",
		"updated_at": "2026-02-21T15:05:24+05:30",
		"is_shared": true,
		"name": "Journey widgets dashboard",
		"last_modified_since": 1771666524,
		"loaded_at": 1771666524,
		"visibility": {
			"group_id": null,
			"visibility": 3,
			"workspace_id": null
		},
		"widgets": DEFAULT_JOURNEY_ACTIVITIES_WIDGETS
	},
	{
		"id": 2502,
		"created_at": "2026-02-19T14:56:01+05:30",
		"updated_at": "2026-02-21T15:05:24+05:30",
		"is_shared": true,
		"name": "Journey widgets dashboard",
		"last_modified_since": 1771666524,
		"loaded_at": 1771666524,
		"visibility": {
			"group_id": null,
			"visibility": 3,
			"workspace_id": null
		},
		"widgets": CUSTOM_JOURNEY_ACTIVITIES_WIDGETS
	}
];