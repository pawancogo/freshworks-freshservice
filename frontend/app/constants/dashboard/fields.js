const VISIBILITY_VALUE = {
	ALL     : '1',
	GROUP   : '2',
	ONLY_ME : '3',
	WORKSPACE: '4',
}

const VISIBILITY_OPTIONS = [{
		id: VISIBILITY_VALUE.ONLY_ME,
		label: 'fs.dashboard.team_dashboard.visibility.me_only'
	},
	{
		id: VISIBILITY_VALUE.ALL,
		label: 'fs.dashboard.team_dashboard.visibility.all_agents'
	},
	{
		id: VISIBILITY_VALUE.GROUP,
		label: 'fs.dashboard.team_dashboard.visibility.groups'
	}
];

const VISIBILITY_OPTIONS_MULTI_WS = [...VISIBILITY_OPTIONS, {
	id: VISIBILITY_VALUE.WORKSPACE,
	label: 'fs.dashboard.team_dashboard.visibility.workspace'
} ]

const MAX_DASHBOARD_COUNT = 20;

export {
	VISIBILITY_OPTIONS,
	VISIBILITY_VALUE,
	VISIBILITY_OPTIONS_MULTI_WS,
	MAX_DASHBOARD_COUNT
};
