const DEFAULT_WIDGETS = [
	{
		'id': 1000092028,
		'module_type': 1,
		'name': 'Overdue Tickets',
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
	}, {
		'id': 100009204567,
		'module_type': 5,
		'name': 'My Tasks - Overdue2',
		'active': true,
		'type': 0,
		'x': 1,
		'y': 0,
		'height': 1,
		'width': 1,
		'config_data': {
			'filter_id': 'mytasks',
			'sub_filter_id': '2',
			'threshold_min': 12,
			'color': 'violet-light-slate-blue',
			'threshold_alert': 11,
		},
	}, {
		'id': 1000092253,
		'module_type': 1,
		'name': 'Unresolved Tickets by Priority',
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
	}, {
		'id': 1000092029,
		'module_type': 1,
		'name': 'Custom label',
		'active': true,
		'type': 1,
		'x': 0,
		'y': 1,
		'height': 3,
		'width': 2,
		'config_data': {
			'filter_id': 1000201461, 'category': 'after_tfg_24241'
		}
	}, {
		'id': 1000092031,
		'module_type': 0,
		'name': 'Leaderboard 1',
		'active': true,
		'type': 2,
		'x': 2,
		'y': 1,
		'height': 2,
		'width': 2,
		'config_data': {
			'filter_id': null, 'workspace_id': 8,
		}
	}, {
		'id': 1000092032,
		'module_type': 0,
		'name': 'Leaderboard 2',
		'active': true,
		'type': 2,
		'x': 3,
		'y': 1,
		'height': 2,
		'width': 2,
		'config_data': {
			'filter_id': null, 'workspace_id': 8,
		}
	}, {
		'id': 1000092463,
		'module_type': 0,
		'name': 'Acting Group',
		'active': true,
		'type': 4,
		'x': 4,
		'y': 4,
		'height': 2,
		'width': 2,
		'config_data': {
			'group': '1000205504'
		}
	}, {
		'id': 1000092465,
		'module_type': 0,
		'name': 'Ticket SLA metrics - Me (FD agent)',
		'active': true,
		'type': 7,
		'x': 0,
		'y': 6,
		'height': 3,
		'width': 2,
		'config_data': {
			'group': '-1'
		}
	},
	{
		"id": 310432,
		"module_type": 5,
		"name": "My Tasks by Assigned to",
		"active": true,
		"type": 5,
		"x": 2,
		"y": 6,
		"height": 3,
		"width": 2,
		"config_data": {
			"filter_id": 245454,
			"category": "owner_id"
		}
	}
];

const DEFAULT_JOURNEY_ACTIVITIES_WIDGETS = [
	{
		"id": 37945,
		"module_type": 9,
		"name": "In-progress Activities",
		"active": true,
		"type": 0,
		"x": 0,
		"y": 0,
		"height": 1,
		"width": 1,
		"config_data": {
			"filter_id": "in_progress_activities",
			"threshold_min": 30,
			"color": "white",
			"threshold_alert": null,
			"sub_module_type": "Journeys::JourneyRequestActivity"
		}
	},
	{
		"id": 37971,
		"module_type": 9,
		"name": "In-progress Activities by Status",
		"active": true,
		"type": 1,
		"x": 1,
		"y": 0,
		"height": 3,
		"width": 2,
		"config_data": {
			"filter_id": "in_progress_activities",
			"sub_module_type": "Journeys::JourneyRequestActivity",
			"category": "status",
			"options": null
		}
	},
	{
		"id": 37947,
		"module_type": 9,
		"name": "In-progress Activities by Activity Type",
		"active": true,
		"type": 5,
		"x": 3,
		"y": 0,
		"height": 3,
		"width": 2,
		"config_data": {
			"filter_id": "in_progress_activities",
			"category": "type",
			"sub_module_type": "Journeys::JourneyRequestActivity",
			"options": null
		}
	}
];

const CUSTOM_JOURNEY_ACTIVITIES_WIDGETS = [
  {
      "id": 40301,
      "module_type": 9,
      "name": "All Activities",
      "active": true,
      "type": 0,
      "x": 0,
      "y": 0,
      "height": 1,
      "width": 1,
      "config_data": {
          "filter_id": "all_activities",
          "threshold_min": null,
          "color": "white",
          "threshold_alert": null,
          "sub_module_type": "Journeys::JourneyRequestActivity"
      }
  },
  {
      "id": 40302,
      "module_type": 9,
      "name": "All Activities by Journey type",
      "active": true,
      "type": 1,
      "x": 1,
      "y": 0,
      "height": 3,
      "width": 2,
      "config_data": {
          "filter_id": "all_activities",
          "sub_module_type": "Journeys::JourneyRequestActivity",
          "category": "journey_request_type",
          "options": {
              "column_name": "journeyrequest.type"
          }
      }
  },
  {
      "id": 40304,
      "module_type": 9,
      "name": "All Activities by Journey Request Status",
      "active": true,
      "type": 5,
      "x": 3,
      "y": 0,
      "height": 3,
      "width": 2,
      "config_data": {
          "filter_id": "all_activities",
          "sub_module_type": "Journeys::JourneyRequestActivity",
          "category": "journey_request_status",
          "options": {
              "column_name": "journeyrequest.status"
          }
      }
  },
  {
      "id": 40305,
      "module_type": 9,
      "name": "All Activities by Assigned to",
      "active": true,
      "type": 1,
      "x": 0,
      "y": 3,
      "height": 3,
      "width": 2,
      "config_data": {
          "filter_id": "all_activities",
          "sub_module_type": "Journeys::JourneyRequestActivity",
          "category": "assignee_id",
          "options": null
      }
  },
  {
      "id": 40306,
      "module_type": 9,
      "name": "All Activities by Assigned to PIE",
      "active": true,
      "type": 5,
      "x": 2,
      "y": 3,
      "height": 3,
      "width": 2,
      "config_data": {
          "filter_id": "all_activities",
          "sub_module_type": "Journeys::JourneyRequestActivity",
          "category": "assignee_id",
          "options": null
      }
  }
];

export {
  DEFAULT_WIDGETS,
  DEFAULT_JOURNEY_ACTIVITIES_WIDGETS,
  CUSTOM_JOURNEY_ACTIVITIES_WIDGETS
}