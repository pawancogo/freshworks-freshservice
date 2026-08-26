import USERS from 'freshservice/mirage/fixtures/users';

const widgetFormData = {
	scorecard: {
		'filters': [{
			'id': 'mytasks',
			'name': 'Task 1',
			'default': false,
		}, {
			'id': 'task2',
			'name': 'Task 2',
			'default': false,
			'workspace_meta': {
				"display_id": 8,
				"logo_id": 1,
				"name": "HR Admin",
			}
		}],
		'category': [],
		'groups': [],
		'sub_filters': [{
			'id': 1,
			'name': 'Due Today',
			'default': false
		}, {
			'id': 2,
			'name': 'Overdue',
			'default': false
		}],
	},
	barchart: {
		'filters': [{
			'id': 1000201461,
			'name': 'req in res',
			'default': false
		}, {
			'id': 1000201230,
			'name': 'CHECK TABLE',
			'default': false,
			'workspace_meta': {
				"display_id": 8,
				"logo_id": 1,
				"name": "HR Admin",
			}
		}],
		'category': [{
			'value': 'after_tfg_24241',
			'name': 'after tfg',
			'default': false,
			'workspace_id': 1
		}, {
			'value': 'alloc_status_24241',
			'name': 'alloc status',
			'default': false,
			'workspace_id': 1
		}],
		'groups': [],
		'sub_filters': [],
	},
	piechart: {
		'filters': [{
			'id': 1000201461,
			'name': 'req in res',
			'default': false
		}, {
			'id': 1000201230,
			'name': 'CHECK TABLE',
			'default': false,
			'workspace_meta': {
				"display_id": 8,
				"logo_id": 1,
				"name": "HR Admin",
			}
		}],
		'category': [{
			'value': 'after_tfg_24241',
			'name': 'after tfg',
			'default': false,
			'workspace_id': 1
		}, {
			'value': 'alloc_status_24241',
			'name': 'alloc status',
			'default': false,
			'workspace_id': 1
		}],
		'groups': [],
		'sub_filters': [],
	},
	leaderboard: {
		'filters': null,
		'category': [],
		'groups': [],
		'sub_filters': [],
	},
	approval: {
		'filters': null,
		'category': [],
		'groups': [],
		'sub_filters': [],
	},
	agent_availability: {
		'filters': null,
		'category': [],
		'groups': [{
			'name': 'Acting Group',
			'value': 1000205504
		}, {
			'name': 'Capacity Management Team',
			'value': 1000186857
		}],
		'sub_filters': [],
	},
	avg_resolution: {
		'filters': null,
		'category': [],
		'groups': [{
			'name': 'Acting Group',
			'value': 1000205504
		}, {
			'name': 'Capacity Management Team',
			'value': 1000186857
		}],
		'sub_filters': [],
	},
	sla: {
		'filters': null,
		'category': [],
		'groups': [{
			'name': 'Me (FD agent)',
			'value': -1
		}, {
			'name': 'AAA Group',
			'value': 1000206400
		}],
		'sub_filters': [],
	},
	avg_first_response: {
		'filters': null,
		'category': [],
		'groups': [{
			'name': 'Me (FD agent)',
			'value': -1
		}, {
			'name': 'AAA Group',
			'value': 1000206400
		}],
		'sub_filters': [],
	},
	achievement: {
		'filters': null,
		'category': [],
		'groups': [],
		'sub_filters': []
	},
};

const widgetPreviewData = {
	scorecard: {
		'count': 15,
		'module_url': '/itil/s/view/'
	},
	barchart: {
		'filter_type': '1000201461',
		'category_type': 'after_tfg',
		'category_label': 'after tfg',
		'field_type': 'nested_field',
		'items_count': 21,
		'module_url': '/a/tickets/view/',
		'module_type': 'tickets',
		'default_field': false,
		'datasource': null,
		'chart_details': [
			{
				'id': 1,
				'count': 1,
				'label': 'Low'
			},
			{
				'id': 2,
				'count': 2,
				'label': 'High'
			},
			{
				'id': 3,
				'count': 3,
				'label': 'Medium'
			},
			{
				'id': 4,
				'count': 4,
				'label': 'Urgent',
				'disabled': true
			},
			{
				'id': 5,
				'count': 5,
				'label': 'custom_1',
			},
			{
				'id': 6,
				'count': 6,
				'label': 'custom_2',
			}
		]
	},
	piechart: {
		'filter_type': '1000201461',
		'category_type': 'after_tfg',
		'category_label': 'after tfg',
		'field_type': 'nested_field',
		'items_count': 21,
		'module_url': '/a/tickets/view/',
		'module_type': 'tickets',
		'default_field': false,
		'datasource': null,
		'chart_details': [
			{
				'id': 1,
				'count': 1,
				'label': 'Low'
			},
			{
				'id': 2,
				'count': 2,
				'label': 'High'
			},
			{
				'id': 3,
				'count': 3,
				'label': 'Medium'
			},
			{
				'id': 4,
				'count': 4,
				'label': 'Urgent',
				'disabled': true
			},
			{
				'id': 5,
				'count': 5,
				'label': 'custom_1',
			},
			{
				'id': 6,
				'count': 6,
				'label': 'custom_2',
			},
			{
				'id': 7,
				'count': 7,
				'label': 'item1 &amp; item2'
			}
		]
	},
	problem_pie_chart: {
		'filter_type': '1000201461',
		'category_type': 'after_tfg',
		'category_label': 'after tfg',
		'field_type': 'nested_field',
		'items_count': 21,
		'module_url': '/a/problems/view/',
		'module_type': 'problems',
		'default_field': false,
		'datasource': null,
		'chart_details': [
			{
				'id': 1,
				'count': 1,
				'label': 'Low'
			},
			{
				'id': 2,
				'count': 2,
				'label': 'High'
			},
			{
				'id': 3,
				'count': 3,
				'label': 'Medium'
			},
			{
				'id': 4,
				'count': 4,
				'label': 'Urgent',
				'disabled': true
			},
		]
	},
	release_pie_chart: {
		'filter_type': '1000201461',
		'category_type': 'after_tfg',
		'category_label': 'after tfg',
		'field_type': 'nested_field',
		'items_count': 21,
		'module_url': '/a/releases/view/',
		'module_type': 'releases',
		'default_field': false,
		'datasource': null,
		'chart_details': [
			{
				'id': 1,
				'count': 1,
				'label': 'Low'
			},
			{
				'id': 2,
				'count': 2,
				'label': 'High'
			},
			{
				'id': 3,
				'count': 3,
				'label': 'Medium'
			},
			{
				'id': 4,
				'count': 4,
				'label': 'Urgent',
				'disabled': true
			},
		]
	},
	leaderboard: {
		'mvp': {
			'user': USERS[0],
			'user_image': 'https://ritikesh-org.myfreshworks.com/api/v2/users/530675793009733416/image?variant=ORIGINAL'
		},
		'sharpshooter': {
			'user': USERS[1],
			'user_image': 'https://ritikesh-org.myfreshworks.com/api/v2/users/244317537530864282/image?variant=ORIGINAL'
		}
	},
	approval: {
		'count': 2,
	},
	agent_availability: {
		'available': 5,
		'unavailable': 2,
		'group': 'Acting Group',
	},
	avg_resolution: {
		'url': 'https://random.testxyzfreshservice.com',
	},
	sla: {
		'url': 'https://random.testxyzfreshservice.com',
	},
	avg_first_response: {
		'url': 'https://random.testxyzfreshservice.com',
	},
	achievement: {
		'current_level': {
			'scoreboard_level': {
				'id': 1000084972,
				'account_id': 24241,
				'points': 100,
				'name': 'Beginner',
				'created_at': '2015-05-27T19:57:30+10:00',
				'updated_at': '2015-05-27T19:57:30+10:00',
				'workspace_id': 2
			}
		},
		'current_points': 110,
		'next_level': {
			'scoreboard_level': {
				'id': 1000084973,
				'account_id': 24241,
				'points': 2500,
				'name': 'Intermediate',
				'created_at': '2015-05-27T19:57:30+10:00',
				'updated_at': '2015-05-27T19:57:30+10:00',
				'workspace_id': 2
			}
		},
		'quests': [{
			'badge': 'explorer',
			'quest': {
				'name': 'Quest 1'
			},
		}]
	},
}

const widgetPreviewDetailsData = {
	agent_availability: {
		'agents': [
			{
				'name': 'FD agent',
				'id': 1001109911,
				'avatar_url': null,
				'available': true,
				'since': 'Since 2 minutes 2 seconds'
			},
			{
				'name': 'Abc Changed Last Name',
				'id': 1001321920,
				'avatar_url': null,
				'available': true,
				'since': 'NA'
			},
			{
				'name': 'view ticket access test',
				'id': 1001370299,
				'avatar_url': null,
				'available': true,
				'since': 'NA'
			}
		],
		'name': 'Acting Group',
		'id': 1000205504
	},
}

const widgetRealData = [
	{
		'id': 1000092028,
		'widget_data': widgetPreviewData.scorecard,
	},
	{
		id: 100009204567,
		widget_data: {
			count: 16,
			module_url: '/tasks/dashboard?on=',
		}
	},
	{
		'id': 1000092253,
		'widget_data': widgetPreviewData.piechart,
	},
	{
		'id': 1000092029,
		'widget_data': widgetPreviewData.barchart,
	},
	{
		'id': 1000092230,
		'widget_data': widgetPreviewData.problem_pie_chart,
	},
	{
		'id': 1000092231,
		'widget_data': widgetPreviewData.scorecard,
	},
	{
		'id': 1000092235,
		'widget_data': widgetPreviewData.release_pie_chart,
	},
	{
		'id': 1000092236,
		'widget_data': widgetPreviewData.scorecard,
	},

	{
		'id': 1000092031,
		'widget_data': {
			...widgetPreviewData.leaderboard,
			'love': {
				'user': USERS[2],
				'user_image': 'https://ritikesh-org.myfreshworks.com/api/v2/users/244317537530864282/image?variant=ORIGINAL'
			},
		},
	},
	{
		'id': 1000092032,
		'widget_data': widgetPreviewData.leaderboard,
	},
	{
		'id': 1000092463,
		'widget_data': widgetPreviewData.agent_availability,
	},
	{
		'id': 1000092465,
		'widget_data': widgetPreviewData.sla,
	},
]

export default {
	widgetFormData,
	widgetPreviewData,
	widgetPreviewDetailsData,
	widgetRealData,
}
